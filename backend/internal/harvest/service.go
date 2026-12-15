// Package harvest ghi các lần thu hoạch theo phân loại (WF-09), cảnh báo thời gian cách ly
// và tổng hợp sản lượng mùa vụ (WF-05). Giá và người mua nằm ở phiếu bán (package sales).
package harvest

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

type Item struct {
	ID        uuid.UUID       `json:"id"`
	GradeID   uuid.UUID       `json:"grade_id"`
	GradeName string          `json:"grade_name"`
	WeightKg  decimal.Decimal `json:"weight_kg"`
}

// PHIWarning: hoạt động phun thuốc mà thời gian cách ly chưa hết vào ngày thu hoạch.
// Chỉ là cảnh báo dựa trên dữ liệu đã ghi, không chặn việc lưu (WF-09).
type PHIWarning struct {
	ActivityID  uuid.UUID  `json:"activity_id"`
	PerformedOn string     `json:"performed_on"`
	ProductName string     `json:"product_name"`
	PHIDays     int        `json:"phi_days"`
	SafeFrom    string     `json:"safe_from"`
	BlockID     *uuid.UUID `json:"block_id"`
	BlockName   *string    `json:"block_name"`
}

type Harvest struct {
	ID           uuid.UUID       `json:"id"`
	FarmID       uuid.UUID       `json:"farm_id"`
	OrchardID    uuid.UUID       `json:"orchard_id"`
	OrchardName  string          `json:"orchard_name"`
	BlockID      *uuid.UUID      `json:"block_id"`
	BlockName    *string         `json:"block_name"`
	CropCycleID  *uuid.UUID      `json:"crop_cycle_id"`
	HarvestedOn  string          `json:"harvested_on"`
	Status       string          `json:"status"`
	Notes        *string         `json:"notes"`
	SaleID       *uuid.UUID      `json:"sale_id"`
	CancelReason *string         `json:"cancel_reason"`
	TotalKg      decimal.Decimal `json:"total_kg"`
	Items        []Item          `json:"items"`
	Warnings     []PHIWarning    `json:"phi_warnings"`
	Version      int64           `json:"version"`
	CreatedAt    time.Time       `json:"created_at"`
	UpdatedAt    time.Time       `json:"updated_at"`
}

type ItemInput struct {
	GradeID  uuid.UUID `json:"grade_id"`
	WeightKg string    `json:"weight_kg"`
}

type Input struct {
	ID          *uuid.UUID  `json:"id"`
	OrchardID   uuid.UUID   `json:"orchard_id"`
	BlockID     *uuid.UUID  `json:"block_id"`
	HarvestedOn string      `json:"harvested_on"`
	Items       []ItemInput `json:"items"`
	Notes       *string     `json:"notes"`
	Confirm     bool        `json:"confirm"`
	Version     int64       `json:"version"`
}

type parsedItem struct {
	grade  uuid.UUID
	weight decimal.Decimal
}

func (in *Input) validate() ([]parsedItem, map[string]string) {
	d := map[string]string{}
	if in.OrchardID == uuid.Nil {
		d["orchard_id"] = "required"
	}
	if !dbutil.ValidDate(in.HarvestedOn) {
		d["harvested_on"] = "invalid_date"
	}
	if len(in.Items) == 0 {
		d["items"] = "required"
	}
	seen := map[uuid.UUID]bool{}
	var out []parsedItem
	for i, it := range in.Items {
		w, ok := dbutil.ParsePositive(it.WeightKg)
		if !ok {
			d["items."+dbutil.Itoa(i)+".weight_kg"] = "invalid_number"
		}
		if seen[it.GradeID] {
			d["items."+dbutil.Itoa(i)+".grade_id"] = "duplicate"
		}
		seen[it.GradeID] = true
		out = append(out, parsedItem{grade: it.GradeID, weight: w.Round(3)})
	}
	return out, d
}

func (s *Service) checkRefs(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in Input) error {
	if err := dbutil.EnsureInFarm(ctx, tx, "orchards", farmID, in.OrchardID, "orchard_id"); err != nil {
		return err
	}
	if in.BlockID != nil {
		var ok bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM orchard_blocks WHERE id=$1 AND farm_id=$2 AND orchard_id=$3 AND deleted_at IS NULL)`,
			*in.BlockID, farmID, in.OrchardID).Scan(&ok); err != nil {
			return err
		}
		if !ok {
			return httpx.Validation("Khu vực không thuộc vườn đã chọn", map[string]string{"block_id": "not_found"})
		}
	}
	for i, it := range in.Items {
		if err := dbutil.EnsureInFarm(ctx, tx, "harvest_grades", farmID, it.GradeID, "items."+dbutil.Itoa(i)+".grade_id"); err != nil {
			return err
		}
	}
	return nil
}

func (s *Service) writeItems(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID, items []parsedItem) error {
	if _, err := tx.Exec(ctx, `UPDATE harvest_items SET deleted_at=now() WHERE harvest_id=$1 AND deleted_at IS NULL`, id); err != nil {
		return err
	}
	for i, it := range items {
		if _, err := tx.Exec(ctx, `INSERT INTO harvest_items (id, farm_id, harvest_id, grade_id, weight_kg, position) VALUES ($1,$2,$3,$4,$5,$6)`,
			uuid.New(), farmID, id, it.grade, it.weight, i); err != nil {
			return err
		}
	}
	return nil
}

// Save tạo phiếu thu hoạch (nháp hoặc xác nhận ngay).
func (s *Service) Save(ctx context.Context, farmID, userID uuid.UUID, in Input) (*Harvest, error) {
	items, d := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin thu hoạch chưa hợp lệ", d)
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "harvests", farmID, id)
		if err != nil || existed {
			return err
		}
		if err := s.checkRefs(ctx, tx, farmID, in); err != nil {
			return err
		}
		cycle, err := dbutil.CycleAt(ctx, tx, in.OrchardID, in.HarvestedOn)
		if err != nil {
			return err
		}
		status, confirmedAt := statusFor(in.Confirm)
		if _, err := tx.Exec(ctx, `INSERT INTO harvests (id, farm_id, orchard_id, block_id, crop_cycle_id, harvested_on, status, notes,
			created_by, confirmed_at) VALUES ($1,$2,$3,$4,$5,$6::date,$7,$8,$9,$10)`,
			id, farmID, in.OrchardID, in.BlockID, cycle, in.HarvestedOn, status, dbutil.NZ(in.Notes), userID, confirmedAt); err != nil {
			return err
		}
		return s.writeItems(ctx, tx, farmID, id, items)
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func statusFor(confirm bool) (string, *time.Time) {
	if confirm {
		now := time.Now()
		return "CONFIRMED", &now
	}
	return "DRAFT", nil
}

// Update sửa phiếu thu hoạch nháp (có thể xác nhận luôn).
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in Input) (*Harvest, error) {
	items, d := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin thu hoạch chưa hợp lệ", d)
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var version int64
		err := tx.QueryRow(ctx, `SELECT status, version FROM harvests WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &version)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != "DRAFT" {
			return dbutil.ErrNotDraft
		}
		if version != in.Version {
			return dbutil.ErrVersion
		}
		if err := s.checkRefs(ctx, tx, farmID, in); err != nil {
			return err
		}
		cycle, err := dbutil.CycleAt(ctx, tx, in.OrchardID, in.HarvestedOn)
		if err != nil {
			return err
		}
		newStatus, confirmedAt := statusFor(in.Confirm)
		if _, err := tx.Exec(ctx, `UPDATE harvests SET orchard_id=$3, block_id=$4, crop_cycle_id=$5, harvested_on=$6::date, notes=$7,
			status=$8, confirmed_at=$9 WHERE id=$1 AND farm_id=$2`,
			id, farmID, in.OrchardID, in.BlockID, cycle, in.HarvestedOn, dbutil.NZ(in.Notes), newStatus, confirmedAt); err != nil {
			return err
		}
		return s.writeItems(ctx, tx, farmID, id, items)
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func (s *Service) Confirm(ctx context.Context, farmID, id uuid.UUID) (*Harvest, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var orchard uuid.UUID
		var on string
		err := tx.QueryRow(ctx, `UPDATE harvests SET status='CONFIRMED', confirmed_at=now() WHERE id=$1 AND farm_id=$2 AND status='DRAFT'
			AND deleted_at IS NULL RETURNING orchard_id, harvested_on::text`, id, farmID).Scan(&orchard, &on)
		if errors.Is(err, pgx.ErrNoRows) {
			return dbutil.ErrNotDraft
		}
		if err != nil {
			return err
		}
		_, err = dbutil.CycleAt(ctx, tx, orchard, on)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

type CancelInput struct {
	Reason string `json:"reason"`
}

// Cancel hủy phiếu thu hoạch và gỡ khỏi phiếu bán (nếu có).
func (s *Service) Cancel(ctx context.Context, farmID, id uuid.UUID, in CancelInput) (*Harvest, error) {
	reason := strings.TrimSpace(in.Reason)
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status, on string
		var orchard uuid.UUID
		err := tx.QueryRow(ctx, `SELECT status, orchard_id, harvested_on::text FROM harvests WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &orchard, &on)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == "CANCELLED" {
			return nil
		}
		if status == "CONFIRMED" {
			if reason == "" {
				return httpx.Validation("Vui lòng nhập lý do hủy", map[string]string{"reason": "required"})
			}
			if _, err := dbutil.CycleAt(ctx, tx, orchard, on); err != nil {
				return err
			}
		}
		_, err = tx.Exec(ctx, `UPDATE harvests SET status='CANCELLED', cancel_reason=$2, sale_id=NULL WHERE id=$1`, id, dbutil.NZ(&reason))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

const harvestSelect = `SELECT h.id, h.farm_id, h.orchard_id, o.name, h.block_id, b.name, h.crop_cycle_id, h.harvested_on::text, h.status,
	h.notes, h.sale_id, h.cancel_reason, h.version, h.created_at, h.updated_at
	FROM harvests h JOIN orchards o ON o.id=h.orchard_id LEFT JOIN orchard_blocks b ON b.id=h.block_id`

func scanHarvest(r pgx.Row) (Harvest, error) {
	var h Harvest
	err := r.Scan(&h.ID, &h.FarmID, &h.OrchardID, &h.OrchardName, &h.BlockID, &h.BlockName, &h.CropCycleID, &h.HarvestedOn, &h.Status,
		&h.Notes, &h.SaleID, &h.CancelReason, &h.Version, &h.CreatedAt, &h.UpdatedAt)
	return h, err
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Harvest, error) {
	h, err := scanHarvest(s.db.QueryRow(ctx, harvestSelect+` WHERE h.id=$1 AND h.farm_id=$2 AND h.deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	list := []Harvest{h}
	if err := s.attach(ctx, list); err != nil {
		return nil, err
	}
	if h.Status != "CANCELLED" {
		w, err := s.PHIWarnings(ctx, farmID, h.OrchardID, h.BlockID, h.HarvestedOn)
		if err != nil {
			return nil, err
		}
		list[0].Warnings = w
	}
	return &list[0], nil
}

func (s *Service) attach(ctx context.Context, list []Harvest) error {
	if len(list) == 0 {
		return nil
	}
	ids := make([]uuid.UUID, len(list))
	pos := map[uuid.UUID]int{}
	for i := range list {
		ids[i] = list[i].ID
		pos[list[i].ID] = i
		list[i].Items = []Item{}
		list[i].Warnings = []PHIWarning{}
	}
	rows, err := s.db.Query(ctx, `SELECT hi.harvest_id, hi.id, hi.grade_id, g.name, hi.weight_kg FROM harvest_items hi
		JOIN harvest_grades g ON g.id=hi.grade_id WHERE hi.harvest_id = ANY($1) AND hi.deleted_at IS NULL ORDER BY hi.position, g.sort_order`, ids)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var hid uuid.UUID
		var it Item
		if err := rows.Scan(&hid, &it.ID, &it.GradeID, &it.GradeName, &it.WeightKg); err != nil {
			return err
		}
		h := &list[pos[hid]]
		h.Items = append(h.Items, it)
		h.TotalKg = h.TotalKg.Add(it.WeightKg)
	}
	return rows.Err()
}

type ListFilter struct {
	OrchardID   *uuid.UUID
	CropCycleID *uuid.UUID
	Status      string
	Unsold      bool
	Cursor      string
	Limit       int
}

type Page struct {
	Items      []Harvest `json:"items"`
	NextCursor *string   `json:"next_cursor"`
}

func (s *Service) List(ctx context.Context, farmID uuid.UUID, f ListFilter) (*Page, error) {
	if f.Limit <= 0 || f.Limit > 100 {
		f.Limit = 50
	}
	q := harvestSelect + ` WHERE h.farm_id=$1 AND h.deleted_at IS NULL`
	args := []any{farmID}
	add := func(cond string, v ...any) {
		for _, x := range v {
			args = append(args, x)
			cond = strings.Replace(cond, "?", "$"+dbutil.Itoa(len(args)), 1)
		}
		q += " AND " + cond
	}
	if f.OrchardID != nil {
		add("h.orchard_id = ?", *f.OrchardID)
	}
	if f.CropCycleID != nil {
		add("h.crop_cycle_id = ?", *f.CropCycleID)
	}
	switch f.Status {
	case "DRAFT", "CONFIRMED", "CANCELLED":
		add("h.status = ?", f.Status)
	default:
		q += " AND h.status <> 'CANCELLED'"
	}
	if f.Unsold {
		q += " AND h.sale_id IS NULL"
	}
	if f.Cursor != "" {
		parts := strings.SplitN(f.Cursor, "|", 2)
		cid, err := uuid.Parse(parts[len(parts)-1])
		if len(parts) != 2 || !dbutil.ValidDate(parts[0]) || err != nil {
			return nil, httpx.Validation("cursor không hợp lệ", nil)
		}
		add("(h.harvested_on, h.id) < (?::date, ?)", parts[0], cid)
	}
	args = append(args, f.Limit+1)
	q += " ORDER BY h.harvested_on DESC, h.id DESC LIMIT $" + dbutil.Itoa(len(args))
	rows, err := s.db.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Harvest, error) { return scanHarvest(r) })
	if err != nil {
		return nil, err
	}
	p := &Page{Items: items}
	if len(items) > f.Limit {
		p.Items = items[:f.Limit]
		last := p.Items[f.Limit-1]
		c := last.HarvestedOn + "|" + last.ID.String()
		p.NextCursor = &c
	}
	if p.Items == nil {
		p.Items = []Harvest{}
	}
	return p, s.attach(ctx, p.Items)
}

// PHIWarnings liệt kê các lần phun thuốc đã xác nhận trên vườn (cả vườn hoặc đúng khu vực)
// mà ngày thu hoạch còn nằm trong thời gian cách ly.
func (s *Service) PHIWarnings(ctx context.Context, farmID, orchardID uuid.UUID, blockID *uuid.UUID, on string) ([]PHIWarning, error) {
	rows, err := s.db.Query(ctx, `SELECT DISTINCT a.id, a.performed_on::text, p.name, pi.phi_days,
			(a.performed_on + pi.phi_days)::text, t.block_id, b.name
		FROM farm_activities a
		JOIN activity_targets t ON t.activity_id=a.id AND t.deleted_at IS NULL
		LEFT JOIN orchard_blocks b ON b.id=t.block_id
		JOIN activity_products ap ON ap.activity_id=a.id AND ap.deleted_at IS NULL
		JOIN products p ON p.id=ap.product_id
		JOIN pesticide_infos pi ON pi.product_id=p.id AND pi.deleted_at IS NULL
		WHERE a.farm_id=$1 AND a.status='CONFIRMED' AND a.deleted_at IS NULL AND t.orchard_id=$2
			AND ($3::uuid IS NULL OR t.block_id IS NULL OR t.block_id=$3)
			AND pi.phi_days > 0 AND a.performed_on <= $4::date AND a.performed_on + pi.phi_days > $4::date
		ORDER BY 5 DESC, 3`, farmID, orchardID, blockID, on)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (PHIWarning, error) {
		var w PHIWarning
		err := r.Scan(&w.ActivityID, &w.PerformedOn, &w.ProductName, &w.PHIDays, &w.SafeFrom, &w.BlockID, &w.BlockName)
		return w, err
	})
	if out == nil {
		out = []PHIWarning{}
	}
	return out, err
}

type GradeYield struct {
	GradeID  uuid.UUID       `json:"grade_id"`
	Name     string          `json:"name"`
	WeightKg decimal.Decimal `json:"weight_kg"`
}

// Yield là khối sản lượng mùa vụ của WF-05: tổng kg đã xác nhận, theo loại, và năng suất kg/cây
// trên số cây đang cho trái (null khi chưa khai báo cây cho trái).
type Yield struct {
	CropCycleID   uuid.UUID        `json:"crop_cycle_id"`
	HarvestCount  int              `json:"harvest_count"`
	TotalKg       decimal.Decimal  `json:"total_kg"`
	ByGrade       []GradeYield     `json:"by_grade"`
	BearingTrees  int              `json:"bearing_trees"`
	KgPerTree     *decimal.Decimal `json:"kg_per_tree"`
	ExpectedMinKg *decimal.Decimal `json:"expected_yield_min_kg"`
	ExpectedMaxKg *decimal.Decimal `json:"expected_yield_max_kg"`
}

func (s *Service) Yield(ctx context.Context, farmID, cycleID uuid.UUID) (*Yield, error) {
	y := &Yield{CropCycleID: cycleID, ByGrade: []GradeYield{}}
	var orchard uuid.UUID
	err := s.db.QueryRow(ctx, `SELECT orchard_id, expected_yield_min_kg, expected_yield_max_kg FROM crop_cycles
		WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, cycleID, farmID).Scan(&orchard, &y.ExpectedMinKg, &y.ExpectedMaxKg)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	if err := s.db.QueryRow(ctx, `SELECT count(*) FROM harvests WHERE crop_cycle_id=$1 AND status='CONFIRMED' AND deleted_at IS NULL`,
		cycleID).Scan(&y.HarvestCount); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT g.id, g.name, sum(hi.weight_kg) FROM harvest_items hi
		JOIN harvests h ON h.id=hi.harvest_id JOIN harvest_grades g ON g.id=hi.grade_id
		WHERE h.crop_cycle_id=$1 AND h.status='CONFIRMED' AND h.deleted_at IS NULL AND hi.deleted_at IS NULL
		GROUP BY g.id, g.name, g.sort_order ORDER BY g.sort_order`, cycleID)
	if err != nil {
		return nil, err
	}
	y.ByGrade, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (GradeYield, error) {
		var g GradeYield
		err := r.Scan(&g.GradeID, &g.Name, &g.WeightKg)
		return g, err
	})
	if err != nil {
		return nil, err
	}
	for _, g := range y.ByGrade {
		y.TotalKg = y.TotalKg.Add(g.WeightKg)
	}
	if err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(tc.bearing_count), 0) FROM orchard_blocks ob
		LEFT JOIN LATERAL (SELECT bearing_count FROM block_tree_counts t WHERE t.block_id=ob.id AND t.deleted_at IS NULL
			ORDER BY effective_date DESC, created_at DESC LIMIT 1) tc ON true
		WHERE ob.orchard_id=$1 AND ob.deleted_at IS NULL AND ob.status='ACTIVE'`, orchard).Scan(&y.BearingTrees); err != nil {
		return nil, err
	}
	if y.BearingTrees > 0 && y.TotalKg.IsPositive() {
		v := y.TotalKg.Div(decimal.NewFromInt(int64(y.BearingTrees))).Round(1)
		y.KgPerTree = &v
	}
	if y.ByGrade == nil {
		y.ByGrade = []GradeYield{}
	}
	return y, nil
}
