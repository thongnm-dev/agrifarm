package activity

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/inventory"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrNotDraft    = inventory.ErrNotDraft
	sharePlaces    = int32(6)
	qtyPlaces      = int32(3)
	one            = decimal.NewFromInt(1)
	shareTolerance = decimal.RequireFromString("0.0001")
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

type parsedProduct struct {
	ProductInput
	qty, base decimal.Decimal
	water     *decimal.Decimal
}

type parsedLabor struct {
	desc            *string
	days, rate, amt decimal.Decimal
}

type parsedTarget struct {
	orchardID uuid.UUID
	blockID   *uuid.UUID
	share     *decimal.Decimal
	cycleID   *uuid.UUID
	area      decimal.Decimal
}

func (in *Input) validate() (map[string]string, []parsedLabor) {
	d := map[string]string{}
	if !dbutil.ValidDate(in.PerformedOn) {
		d["performed_on"] = "invalid_date"
	}
	if len(in.Targets) == 0 {
		d["targets"] = "required"
	}
	seen := map[string]bool{}
	for i, t := range in.Targets {
		key := t.OrchardID.String()
		if t.BlockID != nil {
			key += "/" + t.BlockID.String()
		}
		if seen[key] {
			d["targets."+itoa(i)] = "duplicate"
		}
		seen[key] = true
		if t.Share != nil {
			if v, ok := dbutil.ParsePositive(*t.Share); !ok || v.GreaterThan(one) {
				d["targets."+itoa(i)+".share"] = "invalid_number"
			}
		}
	}
	for i, p := range in.Products {
		if _, ok := dbutil.ParsePositive(p.Quantity); !ok {
			d["products."+itoa(i)+".quantity"] = "invalid_number"
		}
		if !dbutil.ValidDecimal(p.WaterLiters, false) {
			d["products."+itoa(i)+".water_liters"] = "invalid_number"
		}
	}
	var labors []parsedLabor
	for i, l := range in.Labors {
		days, ok := dbutil.ParsePositive(l.Workdays)
		rate, err := decimal.NewFromString(strings.TrimSpace(l.RateVND))
		if !ok {
			d["labors."+itoa(i)+".workdays"] = "invalid_number"
		}
		if err != nil || rate.IsNegative() {
			d["labors."+itoa(i)+".rate_vnd"] = "invalid_number"
			continue
		}
		// Server tính lại thành tiền = số công × đơn giá (ADR-014).
		labors = append(labors, parsedLabor{desc: dbutil.NZ(l.Description), days: days, rate: rate, amt: dbutil.RoundVND(days.Mul(rate))})
	}
	return d, labors
}

func itoa(i int) string { return decimal.NewFromInt(int64(i)).String() }

// Save tạo hoạt động (nháp hoặc xác nhận ngay).
func (s *Service) Save(ctx context.Context, farmID, userID uuid.UUID, in Input) (*Activity, error) {
	d, labors := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin hoạt động chưa hợp lệ", d)
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "farm_activities", farmID, id)
		if err != nil || existed {
			return err
		}
		if err := s.checkRefs(ctx, tx, farmID, in); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO farm_activities (id, farm_id, activity_type_id, performed_on, performed_by, target_note,
			notes, growth_stage_template_id, replaces_id, created_by) VALUES ($1,$2,$3,$4::date,$5,$6,$7,$8,$9,$10)`,
			id, farmID, in.ActivityTypeID, in.PerformedOn, dbutil.NZ(in.PerformedBy), dbutil.NZ(in.TargetNote), dbutil.NZ(in.Notes),
			in.GrowthStageID, in.ReplacesID, userID); err != nil {
			return err
		}
		if err := s.writeChildren(ctx, tx, farmID, id, in, labors); err != nil {
			return err
		}
		if in.Confirm {
			return s.confirm(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// Update sửa hoạt động còn nháp (thay toàn bộ dòng con). Bản đã xác nhận không sửa được.
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in Input) (*Activity, error) {
	d, labors := in.validate()
	if len(d) > 0 {
		return nil, httpx.Validation("Thông tin hoạt động chưa hợp lệ", d)
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var v int64
		err := tx.QueryRow(ctx, `SELECT status, version FROM farm_activities WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status, &v)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != "DRAFT" {
			return ErrNotDraft
		}
		if v != in.Version {
			return dbutil.ErrVersion
		}
		if err := s.checkRefs(ctx, tx, farmID, in); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_activities SET activity_type_id=$3, performed_on=$4::date, performed_by=$5, target_note=$6,
			notes=$7, growth_stage_template_id=$8 WHERE id=$1 AND farm_id=$2`, id, farmID, in.ActivityTypeID, in.PerformedOn,
			dbutil.NZ(in.PerformedBy), dbutil.NZ(in.TargetNote), dbutil.NZ(in.Notes), in.GrowthStageID); err != nil {
			return err
		}
		for _, t := range []string{"activity_targets", "activity_products", "activity_labors"} {
			if _, err := tx.Exec(ctx, `UPDATE `+t+` SET deleted_at=now() WHERE activity_id=$1 AND deleted_at IS NULL`, id); err != nil {
				return err
			}
		}
		if err := s.writeChildren(ctx, tx, farmID, id, in, labors); err != nil {
			return err
		}
		if in.Confirm {
			return s.confirm(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

func (s *Service) checkRefs(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in Input) error {
	if err := dbutil.EnsureInFarm(ctx, tx, "activity_types", farmID, in.ActivityTypeID, "activity_type_id"); err != nil {
		return err
	}
	if in.GrowthStageID != nil {
		if err := dbutil.EnsureInFarm(ctx, tx, "growth_stage_templates", farmID, *in.GrowthStageID, "growth_stage_template_id"); err != nil {
			return err
		}
	}
	if in.ReplacesID != nil {
		if err := dbutil.EnsureInFarm(ctx, tx, "farm_activities", farmID, *in.ReplacesID, "replaces_id"); err != nil {
			return err
		}
	}
	return nil
}

func (s *Service) writeChildren(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID, in Input, labors []parsedLabor) error {
	targets, err := s.resolveTargets(ctx, tx, farmID, in)
	if err != nil {
		return err
	}
	for i, t := range targets {
		if _, err := tx.Exec(ctx, `INSERT INTO activity_targets (id, farm_id, activity_id, orchard_id, block_id, share, crop_cycle_id, position)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`, uuid.New(), farmID, id, t.orchardID, t.blockID, *t.share, t.cycleID, i); err != nil {
			return err
		}
	}
	for i, p := range in.Products {
		qty, _ := dbutil.ParsePositive(p.Quantity)
		pid, err := inventory.Canonical(ctx, tx, farmID, p.ProductID)
		if err != nil {
			return err
		}
		p.ProductID = pid
		base, err := inventory.ToBase(ctx, tx, farmID, p.ProductID, p.UnitID, qty)
		if err != nil {
			var he *httpx.Error
			if errors.As(err, &he) {
				he = &httpx.Error{Status: he.Status, Code: he.Code, Message: he.Message,
					Details: map[string]string{"products." + itoa(i): he.Code}}
				return he
			}
			return err
		}
		var water *string
		if w := dbutil.NZ(p.WaterLiters); w != nil {
			water = w
		}
		if _, err := tx.Exec(ctx, `INSERT INTO activity_products (id, farm_id, activity_id, product_id, quantity, unit_id, base_quantity,
			water_liters, dosage_note, position) VALUES ($1,$2,$3,$4,$5,$6,$7,$8::numeric,$9,$10)`,
			uuid.New(), farmID, id, p.ProductID, qty, p.UnitID, base.Round(qtyPlaces), water, dbutil.NZ(p.DosageNote), i); err != nil {
			return err
		}
	}
	for i, l := range labors {
		if _, err := tx.Exec(ctx, `INSERT INTO activity_labors (id, farm_id, activity_id, description, workdays, rate_vnd, amount_vnd, position)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`, uuid.New(), farmID, id, l.desc, l.days, l.rate, l.amt, i); err != nil {
			return err
		}
	}
	return nil
}

// resolveTargets kiểm tra vườn/khu vực thuộc trang trại, gắn mùa vụ đang mở của từng vườn
// và tính tỷ lệ chia (nhập tay, theo diện tích, hoặc chia đều).
func (s *Service) resolveTargets(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in Input) ([]parsedTarget, error) {
	out := make([]parsedTarget, len(in.Targets))
	given := 0
	for i, t := range in.Targets {
		pt := parsedTarget{orchardID: t.OrchardID, blockID: t.BlockID}
		var orchardArea, blocksArea *decimal.Decimal
		err := tx.QueryRow(ctx, `SELECT o.area_ha, (SELECT sum(area_ha) FROM orchard_blocks b WHERE b.orchard_id=o.id AND b.deleted_at IS NULL)
			FROM orchards o WHERE o.id=$1 AND o.farm_id=$2 AND o.deleted_at IS NULL`, t.OrchardID, farmID).Scan(&orchardArea, &blocksArea)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.Validation("Vườn không hợp lệ", map[string]string{"targets." + itoa(i) + ".orchard_id": "not_found"})
		}
		if err != nil {
			return nil, err
		}
		switch {
		case orchardArea != nil:
			pt.area = *orchardArea
		case blocksArea != nil:
			pt.area = *blocksArea
		}
		if t.BlockID != nil {
			var blockArea *decimal.Decimal
			err := tx.QueryRow(ctx, `SELECT area_ha FROM orchard_blocks WHERE id=$1 AND farm_id=$2 AND orchard_id=$3 AND deleted_at IS NULL`,
				*t.BlockID, farmID, t.OrchardID).Scan(&blockArea)
			if errors.Is(err, pgx.ErrNoRows) {
				return nil, httpx.Validation("Khu vực không thuộc vườn đã chọn", map[string]string{"targets." + itoa(i) + ".block_id": "not_found"})
			}
			if err != nil {
				return nil, err
			}
			pt.area = decimal.Zero
			if blockArea != nil {
				pt.area = *blockArea
			}
		}
		var cycle uuid.UUID
		err = tx.QueryRow(ctx, `SELECT id FROM crop_cycles WHERE orchard_id=$1 AND status='OPEN' AND deleted_at IS NULL
			AND start_date <= $2::date`, t.OrchardID, in.PerformedOn).Scan(&cycle)
		if err == nil {
			pt.cycleID = &cycle
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return nil, err
		}
		if t.Share != nil {
			v, _ := dbutil.ParsePositive(*t.Share)
			pt.share = &v
			given++
		}
		out[i] = pt
	}
	if given != 0 && given != len(out) {
		return nil, httpx.Validation("Cần nhập tỷ lệ chia cho tất cả vườn hoặc bỏ trống tất cả", map[string]string{"targets": "partial_shares"})
	}
	if given == len(out) {
		sum := decimal.Zero
		for _, t := range out {
			sum = sum.Add(*t.share)
		}
		if sum.Sub(one).Abs().GreaterThan(shareTolerance) {
			return nil, httpx.Validation("Tổng tỷ lệ chia phải bằng 100%", map[string]string{"targets": "shares_not_100"})
		}
		return out, nil
	}
	weights := make([]decimal.Decimal, len(out))
	total := decimal.Zero
	allArea := true
	for i, t := range out {
		if !t.area.IsPositive() {
			allArea = false
		}
		weights[i] = t.area
		total = total.Add(t.area)
	}
	for i := range out {
		if !allArea {
			weights[i] = one
		}
	}
	if !allArea {
		total = decimal.NewFromInt(int64(len(out)))
	}
	shares := Split(one, weights, total, sharePlaces)
	for i := range out {
		v := shares[i]
		out[i].share = &v
	}
	return out, nil
}

// Split chia amount theo trọng số, làm tròn từng phần và dồn phần dư vào phần cuối
// để tổng các phần luôn đúng bằng amount (ADR-017 quy tắc 8).
func Split(amount decimal.Decimal, weights []decimal.Decimal, total decimal.Decimal, places int32) []decimal.Decimal {
	out := make([]decimal.Decimal, len(weights))
	acc := decimal.Zero
	for i, w := range weights {
		if i == len(weights)-1 {
			out[i] = amount.Sub(acc)
			break
		}
		out[i] = amount.Mul(w).Div(total).Round(places)
		acc = acc.Add(out[i])
	}
	return out
}

// Confirm xác nhận hoạt động nháp.
func (s *Service) Confirm(ctx context.Context, farmID, id uuid.UUID) (*Activity, error) {
	if err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error { return s.confirm(ctx, tx, farmID, id) }); err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// confirm xuất kho từng sản phẩm cho từng vườn theo tỷ lệ, ghi chi phí vật tư và nhân công
// theo vườn và mùa vụ, rồi tính lại giá bình quân của các sản phẩm liên quan.
func (s *Service) confirm(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID) error {
	var on string
	if err := tx.QueryRow(ctx, `UPDATE farm_activities SET status='CONFIRMED', confirmed_at=now()
		WHERE id=$1 AND farm_id=$2 AND status='DRAFT' AND deleted_at IS NULL RETURNING performed_on::text`, id, farmID).Scan(&on); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotDraft
		}
		return err
	}
	// Không ghi vào mùa vụ đã chốt.
	var locked bool
	if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM crop_cycles cc WHERE cc.orchard_id IN
		(SELECT orchard_id FROM activity_targets WHERE activity_id=$1 AND deleted_at IS NULL)
		AND cc.status <> 'OPEN' AND cc.deleted_at IS NULL AND $2::date BETWEEN cc.start_date AND COALESCE(cc.end_date, $2::date))`,
		id, on).Scan(&locked); err != nil {
		return err
	}
	if locked {
		return httpx.Conflict("CYCLE_CLOSED", "Ngày thực hiện thuộc mùa vụ đã chốt. Hãy ghi bút toán điều chỉnh")
	}
	rows, err := tx.Query(ctx, `SELECT orchard_id, block_id, crop_cycle_id, share FROM activity_targets
		WHERE activity_id=$1 AND deleted_at IS NULL ORDER BY position, id`, id)
	if err != nil {
		return err
	}
	var targets []parsedTarget
	for rows.Next() {
		var t parsedTarget
		var share decimal.Decimal
		if err := rows.Scan(&t.orchardID, &t.blockID, &t.cycleID, &share); err != nil {
			rows.Close()
			return err
		}
		t.share = &share
		targets = append(targets, t)
	}
	rows.Close()
	shares := make([]decimal.Decimal, len(targets))
	for i, t := range targets {
		shares[i] = *t.share
	}

	rows, err = tx.Query(ctx, `SELECT ap.id, ap.product_id, ap.base_quantity, p.name FROM activity_products ap
		JOIN products p ON p.id = ap.product_id WHERE ap.activity_id=$1 AND ap.deleted_at IS NULL`, id)
	if err != nil {
		return err
	}
	type line struct {
		id, product uuid.UUID
		base        decimal.Decimal
		name        string
	}
	var lines []line
	for rows.Next() {
		var l line
		if err := rows.Scan(&l.id, &l.product, &l.base, &l.name); err != nil {
			rows.Close()
			return err
		}
		lines = append(lines, l)
	}
	rows.Close()

	products := map[uuid.UUID]bool{}
	for _, l := range lines {
		parts := Split(l.base, shares, one, qtyPlaces)
		for i, t := range targets {
			if parts[i].IsZero() {
				continue
			}
			txnID := uuid.New()
			// Vật tư dùng cho vườn có kho riêng được xuất từ kho đó, còn lại từ kho chung (Phase 2).
			wh, err := inventory.OrchardWarehouse(ctx, tx, &t.orchardID)
			if err != nil {
				return err
			}
			if _, err := tx.Exec(ctx, `INSERT INTO inventory_transactions (id, farm_id, product_id, txn_type, occurred_on, base_quantity,
				source_type, source_id, orchard_id, block_id, crop_cycle_id, warehouse_id)
				VALUES ($1,$2,$3,'ISSUE',$4::date,$5,'activity_product',$6,$7,$8,$9,$10)`,
				txnID, farmID, l.product, on, parts[i].Neg(), l.id, t.orchardID, t.blockID, t.cycleID, wh); err != nil {
				return err
			}
			// Số tiền được RecostProduct điền theo giá bình quân.
			if _, err := tx.Exec(ctx, `INSERT INTO financial_transactions (id, farm_id, kind, category, orchard_id, crop_cycle_id, occurred_on,
				amount_vnd, status, description, source_type, source_id) VALUES ($1,$2,'EXPENSE','MATERIAL',$3,$4,$5::date,0,'CONFIRMED',$6,
				'inventory_txn',$7)`, uuid.New(), farmID, t.orchardID, t.cycleID, on, l.name, txnID); err != nil {
				return err
			}
		}
		products[l.product] = true
	}

	var labor decimal.Decimal
	if err := tx.QueryRow(ctx, `SELECT COALESCE(sum(amount_vnd),0) FROM activity_labors WHERE activity_id=$1 AND deleted_at IS NULL`, id).Scan(&labor); err != nil {
		return err
	}
	if labor.IsPositive() {
		parts := Split(labor, shares, one, 0)
		for i, t := range targets {
			if parts[i].IsZero() {
				continue
			}
			if _, err := tx.Exec(ctx, `INSERT INTO financial_transactions (id, farm_id, kind, category, orchard_id, crop_cycle_id, occurred_on,
				paid_on, amount_vnd, status, description, source_type, source_id) VALUES ($1,$2,'EXPENSE','LABOR',$3,$4,$5::date,$5::date,$6,
				'CONFIRMED','Nhân công','activity',$7)`, uuid.New(), farmID, t.orchardID, t.cycleID, on, parts[i], id); err != nil {
				return err
			}
		}
	}
	for p := range products {
		if _, err := inventory.RecostProduct(ctx, tx, farmID, p); err != nil {
			return err
		}
	}
	return nil
}

type CancelInput struct {
	Reason string `json:"reason"`
}

// Cancel hủy hoạt động. Bản đã xác nhận: gỡ xuất kho và chi phí, tính lại giá bình quân.
func (s *Service) Cancel(ctx context.Context, farmID, id uuid.UUID, in CancelInput) (*Activity, error) {
	reason := strings.TrimSpace(in.Reason)
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		err := tx.QueryRow(ctx, `SELECT status FROM farm_activities WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			id, farmID).Scan(&status)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == "CANCELLED" {
			return nil
		}
		if status == "CONFIRMED" && reason == "" {
			return httpx.Validation("Vui lòng nhập lý do hủy", map[string]string{"reason": "required"})
		}
		if _, err := tx.Exec(ctx, `UPDATE farm_activities SET status='CANCELLED', cancel_reason=$2 WHERE id=$1`, id, dbutil.NZ(&reason)); err != nil {
			return err
		}
		if status != "CONFIRMED" {
			return nil
		}
		rows, err := tx.Query(ctx, `UPDATE inventory_transactions SET deleted_at=now()
			WHERE source_type='activity_product' AND source_id IN (SELECT id FROM activity_products WHERE activity_id=$1)
			AND deleted_at IS NULL RETURNING id, product_id`, id)
		if err != nil {
			return err
		}
		var txnIDs []uuid.UUID
		products := map[uuid.UUID]bool{}
		for rows.Next() {
			var tid, pid uuid.UUID
			if err := rows.Scan(&tid, &pid); err != nil {
				rows.Close()
				return err
			}
			txnIDs = append(txnIDs, tid)
			products[pid] = true
		}
		rows.Close()
		if _, err := tx.Exec(ctx, `UPDATE financial_transactions SET status='CANCELLED'
			WHERE (source_type='inventory_txn' AND source_id = ANY($1)) OR (source_type='activity' AND source_id=$2)`, txnIDs, id); err != nil {
			return err
		}
		for p := range products {
			if _, err := inventory.RecostProduct(ctx, tx, farmID, p); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}
