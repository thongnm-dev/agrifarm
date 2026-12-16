package inventory

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

var (
	ErrNotDraft            = dbutil.ErrNotDraft
	ErrPurchaseHasPayments = httpx.Conflict("HAS_PAYMENTS", "Phiếu nhập đã có lần trả tiền. Hãy xóa các lần trả tiền trước khi hủy")
	ErrOverpaid            = httpx.NewError(422, "OVERPAID", "Số tiền trả vượt quá số còn nợ")
	ErrNotOnCredit         = httpx.Conflict("NOT_ON_CREDIT", "Chỉ ghi trả tiền cho phiếu nhập mua chịu đã xác nhận")
)

type PurchaseItem struct {
	ID           uuid.UUID       `json:"id"`
	ProductID    uuid.UUID       `json:"product_id"`
	ProductName  string          `json:"product_name"`
	Quantity     decimal.Decimal `json:"quantity"`
	UnitID       uuid.UUID       `json:"unit_id"`
	UnitCode     string          `json:"unit_code"`
	BaseQuantity decimal.Decimal `json:"base_quantity"`
	UnitPrice    decimal.Decimal `json:"unit_price"`
	AmountVND    decimal.Decimal `json:"amount_vnd"`
	LotCode      *string         `json:"lot_code"`
	ExpiresOn    *string         `json:"expires_on"`
	OrderItemID  *uuid.UUID      `json:"order_item_id"`
}

type Purchase struct {
	ID               uuid.UUID       `json:"id"`
	FarmID           uuid.UUID       `json:"farm_id"`
	PurchasedOn      string          `json:"purchased_on"`
	SupplierID       *uuid.UUID      `json:"supplier_id"`
	SupplierName     *string         `json:"supplier_name"`
	WarehouseID      *uuid.UUID      `json:"warehouse_id"` // nil = kho chung
	OrderID          *uuid.UUID      `json:"order_id"`
	IsOpeningBalance bool            `json:"is_opening_balance"`
	Status           string          `json:"status"`
	TotalVND         decimal.Decimal `json:"total_vnd"`
	PaidOn           *string         `json:"paid_on"`
	OnCredit         bool            `json:"on_credit"`
	DueOn            *string         `json:"due_on"`
	// Chỉ phiếu mua chịu: đã trả nhà cung cấp và còn nợ.
	PaidVND        decimal.Decimal   `json:"paid_vnd"`
	OutstandingVND decimal.Decimal   `json:"outstanding_vnd"`
	Payments       []SupplierPayment `json:"payments"`
	Notes          *string           `json:"notes"`
	Items          []PurchaseItem    `json:"items"`
	Version        int64             `json:"version"`
	CreatedAt      time.Time         `json:"created_at"`
}

type SupplierPayment struct {
	ID        uuid.UUID       `json:"id"`
	PaidOn    string          `json:"paid_on"`
	AmountVND decimal.Decimal `json:"amount_vnd"`
	Method    *string         `json:"method"`
	Notes     *string         `json:"notes"`
}

type PurchaseItemInput struct {
	ProductID uuid.UUID `json:"product_id"`
	Quantity  string    `json:"quantity"`
	UnitID    uuid.UUID `json:"unit_id"`
	// Đơn giá theo đơn vị đã chọn (ví dụ 1.250.000 đ/bao).
	UnitPrice string `json:"unit_price"`
	// Lô hàng (tùy chọn): mã lô in trên bao bì và hạn dùng.
	LotCode   *string `json:"lot_code"`
	ExpiresOn *string `json:"expires_on"`
	// Dòng đơn đặt hàng được nhận (khi nhận hàng từ đơn đặt).
	OrderItemID *uuid.UUID `json:"order_item_id"`
}

type PurchaseInput struct {
	ID               *uuid.UUID `json:"id"`
	PurchasedOn      string     `json:"purchased_on"`
	IsOpeningBalance bool       `json:"is_opening_balance"`
	SupplierID       *uuid.UUID `json:"supplier_id"`
	SupplierName     *string    `json:"supplier_name"`
	WarehouseID      *uuid.UUID `json:"warehouse_id"`
	PaidOn           *string    `json:"paid_on"`
	// Mua chịu: chưa trả tiền lúc nhập, ghi vào công nợ phải trả của nhà cung cấp.
	OnCredit bool                `json:"on_credit"`
	DueOn    *string             `json:"due_on"`
	Notes    *string             `json:"notes"`
	Items    []PurchaseItemInput `json:"items"`
	Confirm  bool                `json:"confirm"`
	Version  int64               `json:"version"`
}

func (in *PurchaseInput) validate() error {
	d := map[string]string{}
	if !dbutil.ValidDate(in.PurchasedOn) {
		d["purchased_on"] = "invalid_date"
	}
	if p := dbutil.NZ(in.PaidOn); p != nil && !dbutil.ValidDate(*p) {
		d["paid_on"] = "invalid_date"
	}
	if p := dbutil.NZ(in.DueOn); p != nil && !dbutil.ValidDate(*p) {
		d["due_on"] = "invalid_date"
	}
	if in.OnCredit && in.IsOpeningBalance {
		d["on_credit"] = "not_allowed_for_opening_balance"
	} else if in.OnCredit && in.SupplierID == nil {
		d["supplier_id"] = "required_for_credit"
	}
	if len(in.Items) == 0 {
		d["items"] = "required"
	}
	for i, it := range in.Items {
		if _, ok := dbutil.ParsePositive(it.Quantity); !ok {
			d["items."+itoa(i)+".quantity"] = "invalid_number"
		}
		if p, err := decimal.NewFromString(it.UnitPrice); err != nil || p.IsNegative() {
			d["items."+itoa(i)+".unit_price"] = "invalid_number"
		}
		if e := dbutil.NZ(it.ExpiresOn); e != nil && !dbutil.ValidDate(*e) {
			d["items."+itoa(i)+".expires_on"] = "invalid_date"
		}
	}
	if len(d) > 0 {
		return httpx.Validation("Phiếu nhập chưa hợp lệ", d)
	}
	if !in.OnCredit {
		in.DueOn = nil
	} else {
		in.PaidOn = nil // tiền ra khi trả nhà cung cấp, không phải lúc nhập
	}
	return nil
}

// resolveSupplier kiểm tra nhà cung cấp thuộc trang trại và lấy tên chuẩn để lưu kèm phiếu.
func resolveSupplier(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in *PurchaseInput) error {
	if err := checkWarehouse(ctx, tx, farmID, in.WarehouseID, "warehouse_id"); err != nil {
		return err
	}
	if in.SupplierID == nil {
		return nil
	}
	var name string
	err := tx.QueryRow(ctx, `SELECT name FROM suppliers WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL`, *in.SupplierID, farmID).Scan(&name)
	if errors.Is(err, pgx.ErrNoRows) {
		return httpx.Validation("Nhà cung cấp không hợp lệ", map[string]string{"supplier_id": "not_found"})
	}
	if err != nil {
		return err
	}
	in.SupplierName = &name
	return nil
}

// SavePurchase tạo phiếu nhập kho (WF-24). confirm=true thì nhập kho và ghi tiền mua ngay.
func (s *Service) SavePurchase(ctx context.Context, farmID, userID uuid.UUID, in PurchaseInput) (*Purchase, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "purchases", farmID, id)
		if err != nil || existed {
			return err
		}
		if err := resolveSupplier(ctx, tx, farmID, &in); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO purchases (id, farm_id, purchased_on, supplier_id, supplier_name, is_opening_balance, paid_on,
			on_credit, due_on, notes, created_by, warehouse_id)
			VALUES ($1,$2,$3::date,$4,$5,$6,$7::date,$8,$9::date,$10,$11,$12)`, id, farmID, in.PurchasedOn, in.SupplierID, dbutil.NZ(in.SupplierName),
			in.IsOpeningBalance, dbutil.NZ(in.PaidOn), in.OnCredit, dbutil.NZ(in.DueOn), dbutil.NZ(in.Notes), userID, in.WarehouseID); err != nil {
			return err
		}
		if err := s.writePurchaseItems(ctx, tx, farmID, id, in.Items); err != nil {
			return err
		}
		if in.Confirm {
			return s.confirmPurchase(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, id)
}

// UpdatePurchase sửa phiếu nhập còn nháp.
func (s *Service) UpdatePurchase(ctx context.Context, farmID, id uuid.UUID, in PurchaseInput) (*Purchase, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if err := lockDraft(ctx, tx, "purchases", farmID, id, in.Version); err != nil {
			return err
		}
		if err := resolveSupplier(ctx, tx, farmID, &in); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE purchases SET purchased_on=$3::date, supplier_id=$4, supplier_name=$5, is_opening_balance=$6,
			paid_on=$7::date, on_credit=$8, due_on=$9::date, notes=$10, warehouse_id=$11
			WHERE id=$1 AND farm_id=$2`, id, farmID, in.PurchasedOn, in.SupplierID, dbutil.NZ(in.SupplierName), in.IsOpeningBalance,
			dbutil.NZ(in.PaidOn), in.OnCredit, dbutil.NZ(in.DueOn), dbutil.NZ(in.Notes), in.WarehouseID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE purchase_items SET deleted_at=now() WHERE purchase_id=$1 AND deleted_at IS NULL`, id); err != nil {
			return err
		}
		if err := s.writePurchaseItems(ctx, tx, farmID, id, in.Items); err != nil {
			return err
		}
		if in.Confirm {
			return s.confirmPurchase(ctx, tx, farmID, id)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, id)
}

// lockDraft khóa dòng và kiểm tra còn ở trạng thái nháp, đúng version.
func lockDraft(ctx context.Context, tx pgx.Tx, table string, farmID, id uuid.UUID, version int64) error {
	var status string
	var v int64
	err := tx.QueryRow(ctx, `SELECT status, version FROM `+pgx.Identifier{table}.Sanitize()+
		` WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, id, farmID).Scan(&status, &v)
	if errors.Is(err, pgx.ErrNoRows) {
		return httpx.ErrNotFound
	}
	if err != nil {
		return err
	}
	if status != "DRAFT" {
		return ErrNotDraft
	}
	if v != version {
		return dbutil.ErrVersion
	}
	return nil
}

func (s *Service) writePurchaseItems(ctx context.Context, tx pgx.Tx, farmID, purchaseID uuid.UUID, items []PurchaseItemInput) error {
	total := decimal.Zero
	for i, it := range items {
		qty, _ := dbutil.ParsePositive(it.Quantity)
		price, _ := decimal.NewFromString(it.UnitPrice)
		pid, err := Canonical(ctx, tx, farmID, it.ProductID)
		if err != nil {
			return err
		}
		it.ProductID = pid
		base, err := ToBase(ctx, tx, farmID, it.ProductID, it.UnitID, qty)
		if err != nil {
			return err
		}
		amount := dbutil.RoundVND(qty.Mul(price))
		// Lưu đơn giá theo đơn vị gốc để tính giá bình quân.
		basePrice := amount.Div(base).Round(costPlaces)
		// Dòng phiếu luôn có id mới: sửa nháp = thay toàn bộ dòng, dòng cũ chỉ đánh dấu xóa.
		itemID := uuid.New()
		if _, err := tx.Exec(ctx, `INSERT INTO purchase_items (id, farm_id, purchase_id, product_id, quantity, unit_id, base_quantity, unit_price,
			amount_vnd, position, lot_code, expires_on, order_item_id)
			VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12::date,$13)`, itemID, farmID, purchaseID, it.ProductID, qty, it.UnitID, base, basePrice,
			amount, i, dbutil.NZ(it.LotCode), dbutil.NZ(it.ExpiresOn), it.OrderItemID); err != nil {
			return httpx.Validation("Dòng sản phẩm "+itoa(i+1)+" không hợp lệ", err.Error())
		}
		total = total.Add(amount)
	}
	_, err := tx.Exec(ctx, `UPDATE purchases SET total_vnd=$2 WHERE id=$1`, purchaseID, total)
	return err
}

// confirmPurchase nhập kho từng dòng và ghi khoản chi tiền mua vật tư (không phải chi phí canh tác, ADR-017).
func (s *Service) confirmPurchase(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID) error {
	var on string
	var opening bool
	var total decimal.Decimal
	var paidOn *string
	if err := tx.QueryRow(ctx, `UPDATE purchases SET status='CONFIRMED' WHERE id=$1 AND farm_id=$2 AND status='DRAFT'
		RETURNING purchased_on::text, is_opening_balance, total_vnd, paid_on::text`, id, farmID).Scan(&on, &opening, &total, &paidOn); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return ErrNotDraft
		}
		return err
	}
	txnType := "RECEIPT"
	if opening {
		txnType = "OPENING"
	}
	var warehouse *uuid.UUID
	if err := tx.QueryRow(ctx, `SELECT warehouse_id FROM purchases WHERE id=$1`, id).Scan(&warehouse); err != nil {
		return err
	}
	rows, err := tx.Query(ctx, `SELECT id, product_id, base_quantity, unit_price, amount_vnd, lot_code, expires_on::text FROM purchase_items
		WHERE purchase_id=$1 AND deleted_at IS NULL`, id)
	if err != nil {
		return err
	}
	type line struct {
		id, product uuid.UUID
		base, price decimal.Decimal
		amount      decimal.Decimal
		lot, expiry *string
	}
	var lines []line
	for rows.Next() {
		var l line
		if err := rows.Scan(&l.id, &l.product, &l.base, &l.price, &l.amount, &l.lot, &l.expiry); err != nil {
			rows.Close()
			return err
		}
		lines = append(lines, l)
	}
	rows.Close()
	products := map[uuid.UUID]bool{}
	for _, l := range lines {
		lotID, err := findOrCreateLot(ctx, tx, farmID, l.product, l.lot, l.expiry)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO inventory_transactions (id, farm_id, product_id, txn_type, occurred_on, base_quantity,
			unit_cost, amount_vnd, source_type, source_id, warehouse_id, lot_id) VALUES ($1,$2,$3,$4,$5::date,$6,$7,$8,'purchase_item',$9,$10,$11)`,
			uuid.New(), farmID, l.product, txnType, on, l.base, l.price, l.amount, l.id, warehouse, lotID); err != nil {
			return err
		}
		products[l.product] = true
	}
	// Tồn đầu kỳ không phải khoản chi trong kỳ dùng ứng dụng.
	if !opening && total.IsPositive() {
		if _, err := tx.Exec(ctx, `INSERT INTO financial_transactions (id, farm_id, kind, category, occurred_on, paid_on, amount_vnd,
			status, description, source_type, source_id) VALUES ($1,$2,'STOCK_PURCHASE','STOCK_PURCHASE',$3::date,$4::date,$5,'CONFIRMED',
			'Mua vật tư nhập kho','purchase',$6)`, uuid.New(), farmID, on, paidOn, total, id); err != nil {
			return err
		}
	}
	for p := range products {
		if _, err := RecostProduct(ctx, tx, farmID, p); err != nil {
			return err
		}
	}
	return nil
}

func (s *Service) ConfirmPurchase(ctx context.Context, farmID, id uuid.UUID) (*Purchase, error) {
	if err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error { return s.confirmPurchase(ctx, tx, farmID, id) }); err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, id)
}

// CancelPurchase hủy phiếu nhập; nếu đã xác nhận thì gỡ biến động kho, khoản chi và tính lại giá.
func (s *Service) CancelPurchase(ctx context.Context, farmID, id uuid.UUID) (*Purchase, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		err := tx.QueryRow(ctx, `SELECT status FROM purchases WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, id, farmID).Scan(&status)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status == "CANCELLED" {
			return nil
		}
		var hasPay bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM supplier_payments WHERE purchase_id=$1 AND deleted_at IS NULL)`, id).Scan(&hasPay); err != nil {
			return err
		}
		if hasPay {
			return ErrPurchaseHasPayments
		}
		if _, err := tx.Exec(ctx, `UPDATE purchases SET status='CANCELLED' WHERE id=$1`, id); err != nil {
			return err
		}
		if status != "CONFIRMED" {
			return nil
		}
		rows, err := tx.Query(ctx, `UPDATE inventory_transactions SET deleted_at=now()
			WHERE source_type='purchase_item' AND source_id IN (SELECT id FROM purchase_items WHERE purchase_id=$1)
			AND deleted_at IS NULL RETURNING product_id`, id)
		if err != nil {
			return err
		}
		products, err := pgx.CollectRows(rows, pgx.RowTo[uuid.UUID])
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE financial_transactions SET status='CANCELLED' WHERE source_type='purchase' AND source_id=$1`, id); err != nil {
			return err
		}
		var order *uuid.UUID
		if err := tx.QueryRow(ctx, `SELECT order_id FROM purchases WHERE id=$1`, id).Scan(&order); err != nil {
			return err
		}
		if order != nil {
			if err := refreshOrderStatus(ctx, tx, *order); err != nil {
				return err
			}
		}
		seen := map[uuid.UUID]bool{}
		for _, p := range products {
			if !seen[p] {
				seen[p] = true
				if _, err := RecostProduct(ctx, tx, farmID, p); err != nil {
					return err
				}
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, id)
}

const purchaseCols = `p.id, p.farm_id, p.purchased_on::text, p.supplier_id, p.supplier_name, p.warehouse_id, p.order_id, p.is_opening_balance, p.status, p.total_vnd,
	p.paid_on::text, p.on_credit, p.due_on::text, COALESCE((SELECT sum(amount_vnd) FROM supplier_payments sp
		WHERE sp.purchase_id=p.id AND sp.deleted_at IS NULL), 0), p.notes, p.version, p.created_at`

func scanPurchase(r pgx.Row) (Purchase, error) {
	var p Purchase
	err := r.Scan(&p.ID, &p.FarmID, &p.PurchasedOn, &p.SupplierID, &p.SupplierName, &p.WarehouseID, &p.OrderID, &p.IsOpeningBalance, &p.Status, &p.TotalVND, &p.PaidOn,
		&p.OnCredit, &p.DueOn, &p.PaidVND, &p.Notes, &p.Version, &p.CreatedAt)
	p.Items = []PurchaseItem{}
	p.Payments = []SupplierPayment{}
	if p.OnCredit && p.Status == "CONFIRMED" {
		p.OutstandingVND = decimal.Max(p.TotalVND.Sub(p.PaidVND), decimal.Zero)
	}
	return p, err
}

func (s *Service) GetPurchase(ctx context.Context, farmID, id uuid.UUID) (*Purchase, error) {
	p, err := scanPurchase(s.db.QueryRow(ctx, `SELECT `+purchaseCols+` FROM purchases p WHERE p.id=$1 AND p.farm_id=$2 AND p.deleted_at IS NULL`, id, farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT pi.id, pi.product_id, p.name, pi.quantity, pi.unit_id, u.code, pi.base_quantity, pi.unit_price, pi.amount_vnd,
		pi.lot_code, pi.expires_on::text, pi.order_item_id
		FROM purchase_items pi JOIN products p ON p.id = pi.product_id JOIN units u ON u.id = pi.unit_id
		WHERE pi.purchase_id=$1 AND pi.deleted_at IS NULL ORDER BY pi.position`, id)
	if err != nil {
		return nil, err
	}
	p.Items, err = pgx.CollectRows(rows, pgx.RowToStructByPos[PurchaseItem])
	if err != nil {
		return nil, err
	}
	prows, err := s.db.Query(ctx, `SELECT id, paid_on::text, amount_vnd, method, notes FROM supplier_payments
		WHERE purchase_id=$1 AND deleted_at IS NULL ORDER BY paid_on, created_at`, id)
	if err != nil {
		return nil, err
	}
	p.Payments, err = pgx.CollectRows(prows, pgx.RowToStructByPos[SupplierPayment])
	if err != nil {
		return nil, err
	}
	if p.Payments == nil {
		p.Payments = []SupplierPayment{}
	}
	return &p, nil
}

func (s *Service) ListPurchases(ctx context.Context, farmID uuid.UUID, limit int) ([]Purchase, error) {
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	rows, err := s.db.Query(ctx, `SELECT `+purchaseCols+` FROM purchases p WHERE p.farm_id=$1 AND p.deleted_at IS NULL
		ORDER BY p.purchased_on DESC, p.created_at DESC LIMIT $2`, farmID, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Purchase, error) { return scanPurchase(r) })
}
