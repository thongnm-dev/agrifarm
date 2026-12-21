package finance

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"
)

// RecentItem là một dòng "Hoạt động gần đây" của WF-02: hoạt động đã xác nhận (kèm chi phí đã ghi nhận),
// phiếu bán đã xác nhận (khoản thu) và khoản thu/chi ghi tay.
type RecentItem struct {
	Type      string           `json:"type"` // activity | sale | transaction
	ID        uuid.UUID        `json:"id"`
	Code      *string          `json:"code"` // mã loại hoạt động hoặc hạng mục
	Title     string           `json:"title"`
	Orchards  *string          `json:"orchards"`
	Date      string           `json:"date"`
	Direction string           `json:"direction"` // OUT | IN
	AmountVND *decimal.Decimal `json:"amount_vnd"`
}

type Dashboard struct {
	Summary    *Summary     `json:"summary"`
	Monthly    []MonthPoint `json:"monthly"`
	Recent     []RecentItem `json:"recent"`
	DraftCount int          `json:"draft_count"`
	// HarvestKg: tổng kg thu hoạch đã xác nhận trong kỳ mùa vụ (ô "Sản lượng" của Tổng quan).
	HarvestKg decimal.Decimal `json:"harvest_kg"`
}

const recentLimit = 8

// Dashboard gom số liệu cho WF-02. withMoney=false (công nhân): bỏ mọi số tiền.
func (s *Service) Dashboard(ctx context.Context, farmID uuid.UUID, sc *Scope, chart string, withMoney bool) (*Dashboard, error) {
	d := &Dashboard{Monthly: []MonthPoint{}}
	var err error
	if withMoney {
		if d.Summary, err = s.Summary(ctx, farmID, sc); err != nil {
			return nil, err
		}
		d.DraftCount = d.Summary.DraftCount
		chartScope := sc
		if chart != "season" {
			if chartScope, err = s.ResolveScope(ctx, farmID, sc.OrchardID, "last6m", "", ""); err != nil {
				return nil, err
			}
		}
		if d.Monthly, err = s.Monthly(ctx, farmID, chartScope); err != nil {
			return nil, err
		}
	} else if d.DraftCount, err = s.DraftCount(ctx, farmID, sc.OrchardID); err != nil {
		return nil, err
	}
	if d.HarvestKg, err = s.HarvestKg(ctx, farmID, sc); err != nil {
		return nil, err
	}
	if d.Recent, err = s.Recent(ctx, farmID, sc.OrchardID, recentLimit); err != nil {
		return nil, err
	}
	if !withMoney {
		for i := range d.Recent {
			d.Recent[i].AmountVND = nil
		}
	}
	return d, nil
}

// HarvestKg cộng kg các lần thu hoạch đã xác nhận trong kỳ (cùng cách lọc kỳ như thu chi).
func (s *Service) HarvestKg(ctx context.Context, farmID uuid.UUID, sc *Scope) (decimal.Decimal, error) {
	cond, args := sc.where("h")
	c, a := bind(cond, args, []any{farmID})
	var kg decimal.Decimal
	err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(i.weight_kg), 0)
		FROM (SELECT id, farm_id, orchard_id, crop_cycle_id, harvested_on AS occurred_on, status, deleted_at FROM harvests) h
		JOIN harvest_items i ON i.harvest_id=h.id AND i.deleted_at IS NULL
		WHERE h.farm_id=$1 AND h.status='CONFIRMED' AND h.deleted_at IS NULL AND `+c, a...).Scan(&kg)
	return kg, err
}

func (s *Service) Recent(ctx context.Context, farmID uuid.UUID, orchardID *uuid.UUID, limit int) ([]RecentItem, error) {
	// Chọn trước `limit` dòng mới nhất (rẻ, dùng chỉ mục), rồi mới tính tên vườn và số tiền của hoạt động
	// cho đúng các dòng đó: tính cho mọi hoạt động rồi mới LIMIT làm Tổng quan chậm vài giây khi nhật ký dài.
	rows, err := s.db.Query(ctx, `
	WITH top AS (
		SELECT * FROM (
			SELECT 'activity' AS type, a.id, at.code, at.name AS title, NULL::text AS orchards,
				a.performed_on AS d, 'OUT' AS dir, NULL::numeric AS amount, a.created_at
			FROM farm_activities a JOIN activity_types at ON at.id=a.activity_type_id
			WHERE a.farm_id=$1 AND a.status='CONFIRMED' AND a.deleted_at IS NULL
				AND ($2::uuid IS NULL OR EXISTS(SELECT 1 FROM activity_targets t WHERE t.activity_id=a.id AND t.orchard_id=$2 AND t.deleted_at IS NULL))
			UNION ALL
			SELECT 'sale', s.id, s.sale_type, 'Bán sầu riêng' || COALESCE(' · ' || b.name, ''), o.name, s.sold_on, 'IN', s.total_vnd, s.created_at
			FROM sales s LEFT JOIN buyers b ON b.id=s.buyer_id LEFT JOIN orchards o ON o.id=s.orchard_id
			WHERE s.farm_id=$1 AND s.status='CONFIRMED' AND s.deleted_at IS NULL AND ($2::uuid IS NULL OR s.orchard_id=$2)
			UNION ALL
			SELECT 'transaction', f.id, f.category, COALESCE(f.description, ''), COALESCE(o.name, 'Chung trang trại'), f.occurred_on,
				CASE WHEN f.kind='REVENUE' THEN 'IN' ELSE 'OUT' END, f.amount_vnd, f.created_at
			FROM financial_transactions f LEFT JOIN orchards o ON o.id=f.orchard_id
			WHERE f.farm_id=$1 AND f.source_type='manual' AND f.status='CONFIRMED' AND f.deleted_at IS NULL AND ($2::uuid IS NULL OR f.orchard_id=$2)
		) x ORDER BY d DESC, created_at DESC LIMIT $3
	)
	SELECT top.type, top.id, top.code, top.title,
		CASE WHEN top.type='activity' THEN
			(SELECT string_agg(o.name, ', ' ORDER BY t.position) FROM activity_targets t JOIN orchards o ON o.id=t.orchard_id
				WHERE t.activity_id=top.id AND t.deleted_at IS NULL)
		ELSE top.orchards END,
		top.d, top.dir,
		CASE WHEN top.type='activity' THEN
			(SELECT sum(f.amount_vnd) FROM financial_transactions f WHERE f.status='CONFIRMED' AND f.deleted_at IS NULL
				AND ($2::uuid IS NULL OR f.orchard_id=$2)
				AND (f.source_type, f.source_id) IN (
					SELECT 'activity', top.id
					UNION ALL
					SELECT 'inventory_txn', it.id FROM inventory_transactions it JOIN activity_products ap ON ap.id=it.source_id
					WHERE it.source_type='activity_product' AND ap.activity_id=top.id))
		ELSE top.amount END,
		top.created_at
	FROM top ORDER BY top.d DESC, top.created_at DESC`, farmID, orchardID, limit)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (RecentItem, error) {
		var it RecentItem
		var d time.Time
		var created time.Time
		err := r.Scan(&it.Type, &it.ID, &it.Code, &it.Title, &it.Orchards, &d, &it.Direction, &it.AmountVND, &created)
		it.Date = d.Format(time.DateOnly)
		if it.Type == "transaction" && it.Title == "" && it.Code != nil {
			it.Title = CategoryName(*it.Code)
		}
		return it, err
	})
	if items == nil {
		items = []RecentItem{}
	}
	return items, err
}
