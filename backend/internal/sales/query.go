package sales

import (
	"context"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const saleSelect = `SELECT s.id, s.farm_id, s.buyer_id, b.name, s.orchard_id, o.name, s.crop_cycle_id, s.sold_on::text, s.sale_type, s.status,
	s.total_vnd, s.notes, s.cancel_reason, s.version, s.created_at, s.updated_at
	FROM sales s LEFT JOIN buyers b ON b.id=s.buyer_id LEFT JOIN orchards o ON o.id=s.orchard_id`

func scanSale(r pgx.Row) (Sale, error) {
	var s Sale
	err := r.Scan(&s.ID, &s.FarmID, &s.BuyerID, &s.BuyerName, &s.OrchardID, &s.OrchardName, &s.CropCycleID, &s.SoldOn, &s.SaleType, &s.Status,
		&s.TotalVND, &s.Notes, &s.CancelReason, &s.Version, &s.CreatedAt, &s.UpdatedAt)
	return s, err
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Sale, error) {
	v, err := scanSale(s.db.QueryRow(ctx, saleSelect+` WHERE s.id=$1 AND s.farm_id=$2 AND s.deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	list := []Sale{v}
	if err := s.attach(ctx, list); err != nil {
		return nil, err
	}
	return &list[0], nil
}

// attach nạp dòng hàng, thanh toán, phiếu thu hoạch và tính số còn phải thu.
func (s *Service) attach(ctx context.Context, list []Sale) error {
	if len(list) == 0 {
		return nil
	}
	ids := make([]uuid.UUID, len(list))
	pos := map[uuid.UUID]int{}
	for i := range list {
		ids[i] = list[i].ID
		pos[list[i].ID] = i
		list[i].Items, list[i].Payments, list[i].Harvests = []Item{}, []Payment{}, []HarvestRef{}
	}
	rows, err := s.db.Query(ctx, `SELECT si.sale_id, si.id, si.grade_id, g.name, si.weight_kg, si.unit_price_vnd, si.amount_vnd
		FROM sale_items si LEFT JOIN harvest_grades g ON g.id=si.grade_id
		WHERE si.sale_id = ANY($1) AND si.deleted_at IS NULL ORDER BY si.position`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var sid uuid.UUID
		var it Item
		if err := rows.Scan(&sid, &it.ID, &it.GradeID, &it.GradeName, &it.WeightKg, &it.UnitPriceVND, &it.AmountVND); err != nil {
			rows.Close()
			return err
		}
		sale := &list[pos[sid]]
		sale.Items = append(sale.Items, it)
		if it.WeightKg != nil {
			sale.TotalKg = sale.TotalKg.Add(*it.WeightKg)
		}
	}
	rows.Close()
	rows, err = s.db.Query(ctx, `SELECT sale_id, id, paid_on::text, amount_vnd, is_deposit, method, notes FROM payments
		WHERE sale_id = ANY($1) AND deleted_at IS NULL ORDER BY paid_on, created_at`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var sid uuid.UUID
		var p Payment
		if err := rows.Scan(&sid, &p.ID, &p.PaidOn, &p.AmountVND, &p.IsDeposit, &p.Method, &p.Notes); err != nil {
			rows.Close()
			return err
		}
		sale := &list[pos[sid]]
		sale.Payments = append(sale.Payments, p)
		sale.PaidVND = sale.PaidVND.Add(p.AmountVND)
	}
	rows.Close()
	rows, err = s.db.Query(ctx, `SELECT h.sale_id, h.id, h.harvested_on::text, o.name, h.status,
			COALESCE((SELECT sum(weight_kg) FROM harvest_items hi WHERE hi.harvest_id=h.id AND hi.deleted_at IS NULL), 0)
		FROM harvests h JOIN orchards o ON o.id=h.orchard_id
		WHERE h.sale_id = ANY($1) AND h.deleted_at IS NULL ORDER BY h.harvested_on`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var sid uuid.UUID
		var h HarvestRef
		if err := rows.Scan(&sid, &h.ID, &h.HarvestedOn, &h.OrchardName, &h.Status, &h.TotalKg); err != nil {
			rows.Close()
			return err
		}
		sale := &list[pos[sid]]
		sale.Harvests = append(sale.Harvests, h)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}
	for i := range list {
		sale := &list[i]
		// Bao vườn: sản lượng lấy từ các lần thu hoạch gắn kèm.
		if sale.TotalKg.IsZero() {
			for _, h := range sale.Harvests {
				sale.TotalKg = sale.TotalKg.Add(h.TotalKg)
			}
		}
		sale.RemainingVND = sale.TotalVND.Sub(sale.PaidVND)
	}
	return nil
}

type ListFilter struct {
	OrchardID *uuid.UUID
	BuyerID   *uuid.UUID
	Status    string
	Unpaid    bool
	Cursor    string
	Limit     int
}

type Page struct {
	Items      []Sale  `json:"items"`
	NextCursor *string `json:"next_cursor"`
}

func (s *Service) List(ctx context.Context, farmID uuid.UUID, f ListFilter) (*Page, error) {
	if f.Limit <= 0 || f.Limit > 100 {
		f.Limit = 50
	}
	q := saleSelect + ` WHERE s.farm_id=$1 AND s.deleted_at IS NULL`
	args := []any{farmID}
	add := func(cond string, v ...any) {
		for _, x := range v {
			args = append(args, x)
			cond = strings.Replace(cond, "?", "$"+dbutil.Itoa(len(args)), 1)
		}
		q += " AND " + cond
	}
	if f.OrchardID != nil {
		add("s.orchard_id = ?", *f.OrchardID)
	}
	if f.BuyerID != nil {
		add("s.buyer_id = ?", *f.BuyerID)
	}
	switch f.Status {
	case "DRAFT", "CONFIRMED", "CANCELLED":
		add("s.status = ?", f.Status)
	default:
		q += " AND s.status <> 'CANCELLED'"
	}
	if f.Unpaid {
		q += " AND s.total_vnd > COALESCE((SELECT sum(amount_vnd) FROM payments p WHERE p.sale_id=s.id AND p.deleted_at IS NULL), 0)"
	}
	if f.Cursor != "" {
		parts := strings.SplitN(f.Cursor, "|", 2)
		cid, err := uuid.Parse(parts[len(parts)-1])
		if len(parts) != 2 || !dbutil.ValidDate(parts[0]) || err != nil {
			return nil, httpx.Validation("cursor không hợp lệ", nil)
		}
		add("(s.sold_on, s.id) < (?::date, ?)", parts[0], cid)
	}
	args = append(args, f.Limit+1)
	q += " ORDER BY s.sold_on DESC, s.id DESC LIMIT $" + dbutil.Itoa(len(args))
	rows, err := s.db.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Sale, error) { return scanSale(r) })
	if err != nil {
		return nil, err
	}
	p := &Page{Items: items}
	if len(items) > f.Limit {
		p.Items = items[:f.Limit]
		last := p.Items[f.Limit-1]
		c := last.SoldOn + "|" + last.ID.String()
		p.NextCursor = &c
	}
	if p.Items == nil {
		p.Items = []Sale{}
	}
	return p, s.attach(ctx, p.Items)
}
