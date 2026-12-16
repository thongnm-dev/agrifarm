package finance

import (
	"context"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Scope là phạm vi tổng hợp: một vườn hoặc tất cả vườn, trong một kỳ.
// Kỳ "mùa vụ" (mặc định, WF-10) lấy mùa vụ gần nhất của từng vườn: gồm các khoản gắn mùa vụ đó
// và các khoản không gắn mùa vụ (vd. chi phí chung trang trại) phát sinh trong khoảng ngày của các mùa vụ.
type Scope struct {
	OrchardID *uuid.UUID  `json:"orchard_id"`
	Period    string      `json:"period"`
	From      string      `json:"from"`
	To        string      `json:"to"`
	Label     string      `json:"label"`
	CycleIDs  []uuid.UUID `json:"crop_cycle_ids,omitempty"`
}

var periods = map[string]bool{"season": true, "month": true, "quarter": true, "year": true, "last6m": true, "custom": true}

// where trả điều kiện SQL (placeholder "?") trên bảng financial_transactions có bí danh a.
func (s *Scope) where(a string) (string, []any) {
	var conds []string
	var args []any
	if s.Period == "season" && len(s.CycleIDs) > 0 {
		conds = append(conds, "("+a+".crop_cycle_id = ANY(?) OR ("+a+".crop_cycle_id IS NULL AND "+a+".occurred_on BETWEEN ?::date AND ?::date))")
		args = append(args, s.CycleIDs, s.From, s.To)
	} else {
		conds = append(conds, a+".occurred_on BETWEEN ?::date AND ?::date")
		args = append(args, s.From, s.To)
	}
	if s.OrchardID != nil {
		conds = append(conds, a+".orchard_id = ?")
		args = append(args, *s.OrchardID)
	}
	return strings.Join(conds, " AND "), args
}

// bind thay "?" bằng $n bắt đầu sau các tham số đã có.
func bind(cond string, args []any, base []any) (string, []any) {
	out := append([]any{}, base...)
	for _, v := range args {
		out = append(out, v)
		cond = strings.Replace(cond, "?", "$"+dbutil.Itoa(len(out)), 1)
	}
	return cond, out
}

func monthStart(t time.Time) time.Time {
	return time.Date(t.Year(), t.Month(), 1, 0, 0, 0, 0, t.Location())
}

// ResolveScope tính khoảng ngày của kỳ. Chưa có mùa vụ nào thì kỳ "mùa vụ" lùi về năm nay.
func (s *Service) ResolveScope(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID, period, from, to string) (*Scope, error) {
	if period == "" {
		period = "season"
	}
	if !periods[period] {
		return nil, httpx.Validation("Kỳ không hợp lệ", map[string]string{"period": "invalid"})
	}
	if orchardID != nil {
		if err := dbutil.EnsureInFarm(ctx, s.db, "orchards", farmID, *orchardID, "orchard_id"); err != nil {
			return nil, err
		}
	}
	// Mọi báo cáo đi qua đây: phân bổ khoản chi chung mới xác nhận trước khi tổng hợp.
	if err := s.AllocatePending(ctx, farmID); err != nil {
		return nil, err
	}
	now := s.now().In(dbutil.VNLocation)
	today := now.Format(time.DateOnly)
	sc := &Scope{OrchardID: orchardID, Period: period, To: today}
	switch period {
	case "season":
		rows, err := s.db.Query(ctx, `SELECT DISTINCT ON (c.orchard_id) c.id, c.name, c.start_date::text, COALESCE(c.end_date, $3::date)::text
			FROM crop_cycles c JOIN orchards o ON o.id = c.orchard_id AND o.deleted_at IS NULL
			WHERE c.farm_id=$1 AND c.deleted_at IS NULL AND ($2::uuid IS NULL OR c.orchard_id=$2) AND c.start_date <= $3::date
			ORDER BY c.orchard_id, (c.status='OPEN') DESC, c.start_date DESC`, farmID, orchardID, today)
		if err != nil {
			return nil, err
		}
		var names []string
		for rows.Next() {
			var id uuid.UUID
			var name, start, end string
			if err := rows.Scan(&id, &name, &start, &end); err != nil {
				rows.Close()
				return nil, err
			}
			sc.CycleIDs = append(sc.CycleIDs, id)
			names = append(names, name)
			if sc.From == "" || start < sc.From {
				sc.From = start
			}
			if len(sc.CycleIDs) == 1 || end > sc.To {
				sc.To = end
			}
		}
		rows.Close()
		if err := rows.Err(); err != nil {
			return nil, err
		}
		if len(sc.CycleIDs) == 0 {
			sc.Period, sc.From, sc.To = "year", now.Format("2006")+"-01-01", today
			sc.Label = "Năm " + now.Format("2006")
			return sc, nil
		}
		if len(names) == 1 {
			sc.Label = names[0]
		} else {
			sc.Label = "Mùa vụ hiện tại"
		}
	case "month":
		sc.From, sc.Label = monthStart(now).Format(time.DateOnly), "Tháng này"
	case "quarter":
		q := (int(now.Month()) - 1) / 3
		sc.From, sc.Label = time.Date(now.Year(), time.Month(q*3+1), 1, 0, 0, 0, 0, now.Location()).Format(time.DateOnly), "Quý này"
	case "year":
		sc.From, sc.Label = now.Format("2006")+"-01-01", "Năm nay"
	case "last6m":
		sc.From, sc.Label = monthStart(now).AddDate(0, -5, 0).Format(time.DateOnly), "6 tháng gần nhất"
	case "custom":
		if !dbutil.ValidDate(from) || !dbutil.ValidDate(to) || from > to {
			return nil, httpx.Validation("Khoảng ngày không hợp lệ", map[string]string{"from": "invalid_date", "to": "invalid_date"})
		}
		sc.From, sc.To, sc.Label = from, to, "Tùy chọn"
	}
	return sc, nil
}
