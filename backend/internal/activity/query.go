package activity

import (
	"context"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const activitySelect = `SELECT a.id, a.farm_id, a.activity_type_id, at.code, at.name, a.performed_on::text, a.status, a.performed_by,
	a.target_note, a.notes, a.growth_stage_template_id, gst.name, a.cancel_reason, a.replaces_id, a.confirmed_at,
	a.version, a.created_at, a.updated_at
	FROM farm_activities a
	JOIN activity_types at ON at.id = a.activity_type_id
	LEFT JOIN growth_stage_templates gst ON gst.id = a.growth_stage_template_id`

func scanActivity(r pgx.Row) (Activity, error) {
	var a Activity
	err := r.Scan(&a.ID, &a.FarmID, &a.ActivityTypeID, &a.ActivityTypeCode, &a.ActivityTypeName, &a.PerformedOn, &a.Status,
		&a.PerformedBy, &a.TargetNote, &a.Notes, &a.GrowthStageID, &a.GrowthStageName, &a.CancelReason, &a.ReplacesID,
		&a.ConfirmedAt, &a.Version, &a.CreatedAt, &a.UpdatedAt)
	a.Targets, a.Products, a.Labors = []Target{}, []ProductLine{}, []LaborLine{}
	return a, err
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Activity, error) {
	a, err := scanActivity(s.db.QueryRow(ctx, activitySelect+` WHERE a.farm_id=$1 AND a.id=$2 AND a.deleted_at IS NULL`, farmID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	items := []Activity{a}
	if err := s.attach(ctx, items); err != nil {
		return nil, err
	}
	return &items[0], nil
}

// attach nạp vườn, sản phẩm, nhân công và chi phí cho danh sách hoạt động.
func (s *Service) attach(ctx context.Context, items []Activity) error {
	if len(items) == 0 {
		return nil
	}
	idx := map[uuid.UUID]int{}
	ids := make([]uuid.UUID, len(items))
	for i, a := range items {
		idx[a.ID], ids[i] = i, a.ID
	}
	rows, err := s.db.Query(ctx, `SELECT t.activity_id, t.orchard_id, o.name, t.block_id, b.name, t.crop_cycle_id, t.share
		FROM activity_targets t JOIN orchards o ON o.id = t.orchard_id LEFT JOIN orchard_blocks b ON b.id = t.block_id
		WHERE t.activity_id = ANY($1) AND t.deleted_at IS NULL ORDER BY t.position, t.id`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var aid uuid.UUID
		var t Target
		if err := rows.Scan(&aid, &t.OrchardID, &t.OrchardName, &t.BlockID, &t.BlockName, &t.CropCycleID, &t.Share); err != nil {
			rows.Close()
			return err
		}
		items[idx[aid]].Targets = append(items[idx[aid]].Targets, t)
	}
	rows.Close()

	rows, err = s.db.Query(ctx, `SELECT ap.activity_id, ap.id, ap.product_id, p.name, ap.quantity, ap.unit_id, u.code, ap.base_quantity, bu.code,
		ap.water_liters, ap.dosage_note, pi.phi_days,
		(SELECT sum(it.amount_vnd) FROM inventory_transactions it WHERE it.source_type='activity_product' AND it.source_id=ap.id
		 AND it.deleted_at IS NULL)
		FROM activity_products ap JOIN products p ON p.id = ap.product_id JOIN units u ON u.id = ap.unit_id
		JOIN units bu ON bu.id = p.base_unit_id
		LEFT JOIN pesticide_infos pi ON pi.product_id = p.id AND pi.deleted_at IS NULL
		WHERE ap.activity_id = ANY($1) AND ap.deleted_at IS NULL ORDER BY ap.position, ap.id`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var aid uuid.UUID
		var l ProductLine
		if err := rows.Scan(&aid, &l.ID, &l.ProductID, &l.ProductName, &l.Quantity, &l.UnitID, &l.UnitCode, &l.BaseQuantity,
			&l.BaseUnitCode, &l.WaterLiters, &l.DosageNote, &l.PHIDays, &l.CostVND); err != nil {
			rows.Close()
			return err
		}
		a := &items[idx[aid]]
		a.Products = append(a.Products, l)
		if l.PHIDays != nil && (a.PHIDays == nil || *l.PHIDays > *a.PHIDays) {
			v := *l.PHIDays
			a.PHIDays = &v
		}
	}
	rows.Close()

	rows, err = s.db.Query(ctx, `SELECT activity_id, id, description, workdays, rate_vnd, amount_vnd FROM activity_labors
		WHERE activity_id = ANY($1) AND deleted_at IS NULL ORDER BY position, id`, ids)
	if err != nil {
		return err
	}
	for rows.Next() {
		var aid uuid.UUID
		var l LaborLine
		if err := rows.Scan(&aid, &l.ID, &l.Description, &l.Workdays, &l.RateVND, &l.AmountVND); err != nil {
			rows.Close()
			return err
		}
		items[idx[aid]].Labors = append(items[idx[aid]].Labors, l)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	for i := range items {
		a := &items[i]
		labor := decimal.Zero
		for _, l := range a.Labors {
			labor = labor.Add(l.AmountVND)
		}
		a.LaborCostVND = &labor
		// Chi phí vật tư chỉ có sau khi xác nhận (giá bình quân do server tính).
		if a.Status == "CONFIRMED" {
			material := decimal.Zero
			for _, p := range a.Products {
				if p.CostVND != nil {
					material = material.Add(*p.CostVND)
				}
			}
			total := material.Add(labor)
			a.MaterialCostVND, a.TotalCostVND = &material, &total
		}
	}
	return nil
}

type ListFilter struct {
	OrchardID *uuid.UUID
	TypeCode  string
	From, To  string
	Status    string
	Cursor    string // "<performed_on>|<id>" của dòng cuối trang trước
	Limit     int
}

type Page struct {
	Items      []Activity `json:"items"`
	NextCursor *string    `json:"next_cursor"`
}

// List: nhật ký chăm sóc (WF-25) có lọc và phân trang, mới nhất trước.
func (s *Service) List(ctx context.Context, farmID uuid.UUID, f ListFilter) (*Page, error) {
	if f.Limit <= 0 || f.Limit > 100 {
		f.Limit = 30
	}
	where := []string{"a.farm_id=$1", "a.deleted_at IS NULL"}
	args := []any{farmID}
	add := func(cond string, v any) {
		args = append(args, v)
		where = append(where, strings.ReplaceAll(cond, "?", "$"+itoa(len(args))))
	}
	if f.OrchardID != nil {
		add("EXISTS(SELECT 1 FROM activity_targets t WHERE t.activity_id=a.id AND t.deleted_at IS NULL AND t.orchard_id=?)", *f.OrchardID)
	}
	if f.TypeCode != "" {
		add("at.code=?", f.TypeCode)
	}
	if dbutil.ValidDate(f.From) {
		add("a.performed_on >= ?::date", f.From)
	}
	if dbutil.ValidDate(f.To) {
		add("a.performed_on <= ?::date", f.To)
	}
	if f.Status != "" {
		add("a.status=?", f.Status)
	} else {
		where = append(where, "a.status <> 'CANCELLED'")
	}
	if date, idStr, ok := strings.Cut(f.Cursor, "|"); ok && dbutil.ValidDate(date) {
		if cid, err := uuid.Parse(idStr); err == nil {
			args = append(args, date, cid)
			n := len(args)
			where = append(where, "(a.performed_on, a.id) < ($"+itoa(n-1)+"::date, $"+itoa(n)+")")
		}
	}
	args = append(args, f.Limit+1)
	rows, err := s.db.Query(ctx, activitySelect+` WHERE `+strings.Join(where, " AND ")+
		` ORDER BY a.performed_on DESC, a.id DESC LIMIT $`+itoa(len(args)), args...)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Activity, error) { return scanActivity(r) })
	if err != nil {
		return nil, err
	}
	page := &Page{Items: items}
	if len(items) > f.Limit {
		page.Items = items[:f.Limit]
		last := page.Items[f.Limit-1]
		c := last.PerformedOn + "|" + last.ID.String()
		page.NextCursor = &c
	}
	if err := s.attach(ctx, page.Items); err != nil {
		return nil, err
	}
	return page, nil
}
