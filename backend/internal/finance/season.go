package finance

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// SeasonReport là báo cáo một mùa vụ của một vườn (Phase 1b): chi phí đã ghi nhận
// (gồm phần chi phí chung được phân bổ), doanh thu, sản lượng và giá thành/kg.
// Giá thành/kg chỉ có khi mùa vụ đã có sản lượng (ADR-017 quy tắc 11).
type SeasonReport struct {
	CycleID      uuid.UUID        `json:"crop_cycle_id"`
	CycleName    string           `json:"crop_cycle_name"`
	Status       string           `json:"status"`
	OrchardID    uuid.UUID        `json:"orchard_id"`
	OrchardName  string           `json:"orchard_name"`
	StartDate    string           `json:"start_date"`
	EndDate      *string          `json:"end_date"`
	Report       *Report          `json:"report"`
	YieldKg      decimal.Decimal  `json:"yield_kg"`
	CostPerKg    *decimal.Decimal `json:"cost_per_kg"`
	RevenuePerKg *decimal.Decimal `json:"revenue_per_kg"`
	// So với mùa vụ trước của cùng vườn (ADR-017 quy tắc 10: ghi rõ so với kỳ nào).
	Previous *SeasonBrief `json:"previous"`
}

type SeasonBrief struct {
	CycleID     uuid.UUID        `json:"crop_cycle_id"`
	CycleName   string           `json:"crop_cycle_name"`
	Status      string           `json:"status"`
	OrchardID   uuid.UUID        `json:"orchard_id"`
	OrchardName string           `json:"orchard_name"`
	StartDate   string           `json:"start_date"`
	EndDate     *string          `json:"end_date"`
	ExpenseVND  decimal.Decimal  `json:"expense_vnd"`
	RevenueVND  decimal.Decimal  `json:"revenue_vnd"`
	ProfitVND   decimal.Decimal  `json:"profit_vnd"`
	YieldKg     decimal.Decimal  `json:"yield_kg"`
	CostPerKg   *decimal.Decimal `json:"cost_per_kg"`
	// Chỉ có ở SeasonReport.Previous khi vụ đang xem chưa chốt: chi phí vụ trước tính tới cùng số ngày
	// kể từ đầu vụ. So vụ mới chạy vài tháng với cả vụ trước thì luôn ra "giảm" và không có nghĩa.
	SameTimeTo         *string          `json:"same_time_to,omitempty"`
	SameTimeExpenseVND *decimal.Decimal `json:"same_time_expense_vnd,omitempty"`
}

const kgPlaces = 0

type cycleRow struct {
	id, orchardID          uuid.UUID
	name, status, orchName string
	start                  string
	end                    *string
}

func (s *Service) loadCycle(ctx context.Context, farmID, cycleID uuid.UUID) (*cycleRow, error) {
	var c cycleRow
	err := s.db.QueryRow(ctx, `SELECT c.id, c.orchard_id, c.name, c.status, o.name, c.start_date::text, c.end_date::text
		FROM crop_cycles c JOIN orchards o ON o.id=c.orchard_id
		WHERE c.id=$1 AND c.farm_id=$2 AND c.deleted_at IS NULL`, cycleID, farmID).
		Scan(&c.id, &c.orchardID, &c.name, &c.status, &c.orchName, &c.start, &c.end)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	return &c, err
}

// cycleScope: các khoản gắn mùa vụ này, cộng khoản không gắn mùa vụ của vườn (kể cả phần
// chi phí chung được phân bổ) phát sinh trong khoảng ngày của mùa vụ.
func (s *Service) cycleScope(c *cycleRow) *Scope {
	to := s.now().In(dbutil.VNLocation).Format(time.DateOnly)
	if c.end != nil {
		to = *c.end
	}
	if to < c.start {
		to = c.start
	}
	oid := c.orchardID
	return &Scope{OrchardID: &oid, Period: "season", From: c.start, To: to, Label: c.name, CycleIDs: []uuid.UUID{c.id}}
}

func (s *Service) yieldKg(ctx context.Context, cycleID uuid.UUID) (decimal.Decimal, error) {
	var kg decimal.Decimal
	err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(hi.weight_kg), 0) FROM harvests h
		JOIN harvest_items hi ON hi.harvest_id=h.id AND hi.deleted_at IS NULL
		WHERE h.crop_cycle_id=$1 AND h.status='CONFIRMED' AND h.deleted_at IS NULL`, cycleID).Scan(&kg)
	return kg, err
}

func perKg(amount, kg decimal.Decimal) *decimal.Decimal {
	if !kg.IsPositive() {
		return nil
	}
	v := amount.Div(kg).Round(kgPlaces)
	return &v
}

func (s *Service) brief(ctx context.Context, farmID uuid.UUID, c *cycleRow) (*SeasonBrief, error) {
	sum, err := s.Summary(ctx, farmID, s.cycleScope(c))
	if err != nil {
		return nil, err
	}
	kg, err := s.yieldKg(ctx, c.id)
	if err != nil {
		return nil, err
	}
	return &SeasonBrief{
		CycleID: c.id, CycleName: c.name, Status: c.status, OrchardID: c.orchardID, OrchardName: c.orchName,
		StartDate: c.start, EndDate: c.end, ExpenseVND: sum.ExpenseVND, RevenueVND: sum.RevenueVND,
		ProfitVND: sum.ProfitVND, YieldKg: kg, CostPerKg: perKg(sum.ExpenseVND, kg),
	}, nil
}

func (s *Service) SeasonReport(ctx context.Context, farmID, cycleID uuid.UUID) (*SeasonReport, error) {
	if err := s.AllocatePending(ctx, farmID); err != nil {
		return nil, err
	}
	c, err := s.loadCycle(ctx, farmID, cycleID)
	if err != nil {
		return nil, err
	}
	rep, err := s.Report(ctx, farmID, s.cycleScope(c))
	if err != nil {
		return nil, err
	}
	kg, err := s.yieldKg(ctx, c.id)
	if err != nil {
		return nil, err
	}
	out := &SeasonReport{
		CycleID: c.id, CycleName: c.name, Status: c.status, OrchardID: c.orchardID, OrchardName: c.orchName,
		StartDate: c.start, EndDate: c.end, Report: rep, YieldKg: kg,
		CostPerKg: perKg(rep.ExpenseVND, kg), RevenuePerKg: perKg(rep.RevenueVND, kg),
	}
	var prevID uuid.UUID
	err = s.db.QueryRow(ctx, `SELECT id FROM crop_cycles WHERE orchard_id=$1 AND farm_id=$2 AND deleted_at IS NULL
		AND start_date < $3::date ORDER BY start_date DESC LIMIT 1`, c.orchardID, farmID, c.start).Scan(&prevID)
	if err == nil {
		pc, err := s.loadCycle(ctx, farmID, prevID)
		if err != nil {
			return nil, err
		}
		if out.Previous, err = s.brief(ctx, farmID, pc); err != nil {
			return nil, err
		}
		if c.end == nil {
			if err := s.addSameTime(ctx, farmID, c, pc, out.Previous); err != nil {
				return nil, err
			}
		}
	} else if !errors.Is(err, pgx.ErrNoRows) {
		return nil, err
	}
	return out, nil
}

// addSameTime tính chi phí vụ trước tới cùng số ngày kể từ đầu vụ như vụ đang mở.
func (s *Service) addSameTime(ctx context.Context, farmID uuid.UUID, cur, prev *cycleRow, out *SeasonBrief) error {
	curScope, prevScope := s.cycleScope(cur), s.cycleScope(prev)
	start, err := time.Parse(time.DateOnly, curScope.From)
	if err != nil {
		return err
	}
	today, err := time.Parse(time.DateOnly, curScope.To)
	if err != nil {
		return err
	}
	prevStart, err := time.Parse(time.DateOnly, prevScope.From)
	if err != nil {
		return err
	}
	to := prevStart.Add(today.Sub(start)).Format(time.DateOnly)
	if to > prevScope.To {
		to = prevScope.To
	}
	// Kỳ "custom" lọc theo ngày phát sinh, không lấy mọi khoản gắn vụ trước như kỳ "season".
	sum, err := s.Summary(ctx, farmID, &Scope{OrchardID: prevScope.OrchardID, Period: "custom", From: prevScope.From, To: to})
	if err != nil {
		return err
	}
	out.SameTimeTo, out.SameTimeExpenseVND = &to, &sum.ExpenseVND
	return nil
}

// Seasons liệt kê các mùa vụ (mới nhất trước) kèm số tóm tắt để so sánh giữa các vụ.
func (s *Service) Seasons(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID) ([]SeasonBrief, error) {
	if err := s.AllocatePending(ctx, farmID); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT c.id, c.orchard_id, c.name, c.status, o.name, c.start_date::text, c.end_date::text
		FROM crop_cycles c JOIN orchards o ON o.id=c.orchard_id AND o.deleted_at IS NULL
		WHERE c.farm_id=$1 AND c.deleted_at IS NULL AND ($2::uuid IS NULL OR c.orchard_id=$2)
		ORDER BY c.start_date DESC, o.name LIMIT 50`, farmID, orchardID)
	if err != nil {
		return nil, err
	}
	cycles, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (cycleRow, error) {
		var c cycleRow
		err := r.Scan(&c.id, &c.orchardID, &c.name, &c.status, &c.orchName, &c.start, &c.end)
		return c, err
	})
	if err != nil {
		return nil, err
	}
	out := make([]SeasonBrief, 0, len(cycles))
	for i := range cycles {
		b, err := s.brief(ctx, farmID, &cycles[i])
		if err != nil {
			return nil, err
		}
		out = append(out, *b)
	}
	return out, nil
}
