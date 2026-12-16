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

// Đơn đặt hàng nhà cung cấp (Phase 2). Đơn chưa làm thay đổi kho hay sổ tiền; mỗi lần nhận hàng
// tạo một phiếu nhập đã xác nhận (tồn kho, tiền mua/công nợ theo phiếu nhập như WF-24).

var (
	ErrOrderClosed   = httpx.Conflict("ORDER_CLOSED", "Đơn đặt hàng đã nhận đủ hoặc đã hủy")
	ErrOrderReceived = httpx.Conflict("ORDER_HAS_RECEIPTS", "Đơn đã nhận hàng một phần, không hủy được. Hãy đóng đơn bằng cách nhận phần còn lại hoặc hủy phiếu nhập")
)

const (
	OrderDraft     = "DRAFT"
	OrderOrdered   = "ORDERED"
	OrderPartial   = "PARTIAL"
	OrderReceived  = "RECEIVED"
	OrderCancelled = "CANCELLED"
)

type OrderItem struct {
	ID           uuid.UUID       `json:"id"`
	ProductID    uuid.UUID       `json:"product_id"`
	ProductName  string          `json:"product_name"`
	Quantity     decimal.Decimal `json:"quantity"`
	UnitID       uuid.UUID       `json:"unit_id"`
	UnitCode     string          `json:"unit_code"`
	BaseQuantity decimal.Decimal `json:"base_quantity"`
	UnitPrice    decimal.Decimal `json:"unit_price"` // theo đơn vị đã chọn
	AmountVND    decimal.Decimal `json:"amount_vnd"`
	// Đã nhận (theo đơn vị gốc, từ các phiếu nhập đã xác nhận) và còn phải nhận theo đơn vị đã chọn.
	ReceivedBase decimal.Decimal `json:"received_base_quantity"`
	Remaining    decimal.Decimal `json:"remaining_quantity"`
}

type Order struct {
	ID            uuid.UUID       `json:"id"`
	SupplierID    *uuid.UUID      `json:"supplier_id"`
	SupplierName  *string         `json:"supplier_name"`
	OrderedOn     string          `json:"ordered_on"`
	ExpectedOn    *string         `json:"expected_on"`
	WarehouseID   *uuid.UUID      `json:"warehouse_id"`
	WarehouseName *string         `json:"warehouse_name"`
	Status        string          `json:"status"`
	TotalVND      decimal.Decimal `json:"total_vnd"`
	Notes         *string         `json:"notes"`
	Overdue       bool            `json:"overdue"` // quá ngày dự kiến mà chưa nhận đủ
	Items         []OrderItem     `json:"items"`
	PurchaseIDs   []uuid.UUID     `json:"purchase_ids"`
	Version       int64           `json:"version"`
	CreatedAt     time.Time       `json:"created_at"`
}

type OrderItemInput struct {
	ProductID uuid.UUID `json:"product_id"`
	Quantity  string    `json:"quantity"`
	UnitID    uuid.UUID `json:"unit_id"`
	UnitPrice string    `json:"unit_price"`
}

type OrderInput struct {
	ID          *uuid.UUID       `json:"id"`
	SupplierID  *uuid.UUID       `json:"supplier_id"`
	OrderedOn   string           `json:"ordered_on"`
	ExpectedOn  *string          `json:"expected_on"`
	WarehouseID *uuid.UUID       `json:"warehouse_id"`
	Notes       *string          `json:"notes"`
	Items       []OrderItemInput `json:"items"`
	Confirm     bool             `json:"confirm"` // true = đã gửi đơn cho nhà cung cấp
	Version     int64            `json:"version"`
}

func (in *OrderInput) validate() error {
	d := map[string]string{}
	if !dbutil.ValidDate(in.OrderedOn) {
		d["ordered_on"] = "invalid_date"
	}
	if e := dbutil.NZ(in.ExpectedOn); e != nil && !dbutil.ValidDate(*e) {
		d["expected_on"] = "invalid_date"
	}
	if in.SupplierID == nil {
		d["supplier_id"] = "required"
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
	}
	if len(d) > 0 {
		return httpx.Validation("Đơn đặt hàng chưa hợp lệ", d)
	}
	return nil
}

func (s *Service) writeOrder(ctx context.Context, tx pgx.Tx, farmID, id uuid.UUID, in OrderInput) error {
	if err := dbutil.EnsureInFarm(ctx, tx, "suppliers", farmID, *in.SupplierID, "supplier_id"); err != nil {
		return err
	}
	if err := checkWarehouse(ctx, tx, farmID, in.WarehouseID, "warehouse_id"); err != nil {
		return err
	}
	if _, err := tx.Exec(ctx, `UPDATE purchase_order_items SET deleted_at=now() WHERE order_id=$1 AND deleted_at IS NULL`, id); err != nil {
		return err
	}
	total := decimal.Zero
	for i, it := range in.Items {
		qty, _ := dbutil.ParsePositive(it.Quantity)
		price, _ := decimal.NewFromString(it.UnitPrice)
		pid, err := Canonical(ctx, tx, farmID, it.ProductID)
		if err != nil {
			return err
		}
		base, err := ToBase(ctx, tx, farmID, pid, it.UnitID, qty)
		if err != nil {
			return err
		}
		amount := dbutil.RoundVND(qty.Mul(price))
		if _, err := tx.Exec(ctx, `INSERT INTO purchase_order_items (id, farm_id, order_id, product_id, quantity, unit_id, base_quantity,
			unit_price, amount_vnd, position) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`, uuid.New(), farmID, id, pid, qty, it.UnitID, base,
			price, amount, i); err != nil {
			return httpx.Validation("Dòng sản phẩm "+itoa(i+1)+" không hợp lệ", err.Error())
		}
		total = total.Add(amount)
	}
	status := OrderDraft
	if in.Confirm {
		status = OrderOrdered
	}
	_, err := tx.Exec(ctx, `UPDATE purchase_orders SET supplier_id=$2, ordered_on=$3::date, expected_on=$4::date, warehouse_id=$5, notes=$6,
		total_vnd=$7, status=$8 WHERE id=$1`, id, in.SupplierID, in.OrderedOn, dbutil.NZ(in.ExpectedOn), in.WarehouseID, dbutil.NZ(in.Notes),
		total, status)
	return err
}

func (s *Service) SaveOrder(ctx context.Context, farmID, userID uuid.UUID, in OrderInput) (*Order, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "purchase_orders", farmID, id)
		if err != nil || existed {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO purchase_orders (id, farm_id, ordered_on, created_by) VALUES ($1,$2,$3::date,$4)`,
			id, farmID, in.OrderedOn, userID); err != nil {
			return err
		}
		return s.writeOrder(ctx, tx, farmID, id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetOrder(ctx, farmID, id)
}

// UpdateOrder sửa đơn còn nháp (có thể chuyển sang đã đặt bằng confirm=true).
func (s *Service) UpdateOrder(ctx context.Context, farmID, id uuid.UUID, in OrderInput) (*Order, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if err := lockDraft(ctx, tx, "purchase_orders", farmID, id, in.Version); err != nil {
			return err
		}
		return s.writeOrder(ctx, tx, farmID, id, in)
	})
	if err != nil {
		return nil, err
	}
	return s.GetOrder(ctx, farmID, id)
}

// CancelOrder hủy đơn chưa nhận hàng.
func (s *Service) CancelOrder(ctx context.Context, farmID, id uuid.UUID) (*Order, error) {
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		err := tx.QueryRow(ctx, `SELECT status FROM purchase_orders WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`, id, farmID).Scan(&status)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		switch status {
		case OrderCancelled:
			return nil
		case OrderPartial, OrderReceived:
			return ErrOrderReceived
		}
		_, err = tx.Exec(ctx, `UPDATE purchase_orders SET status='CANCELLED' WHERE id=$1`, id)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetOrder(ctx, farmID, id)
}

type ReceiveItemInput struct {
	OrderItemID uuid.UUID `json:"order_item_id"`
	Quantity    string    `json:"quantity"`   // theo đơn vị của dòng đơn
	UnitPrice   *string   `json:"unit_price"` // bỏ trống = giá trên đơn
	LotCode     *string   `json:"lot_code"`
	ExpiresOn   *string   `json:"expires_on"`
}

type ReceiveInput struct {
	ID          *uuid.UUID         `json:"id"` // id phiếu nhập được tạo
	ReceivedOn  string             `json:"received_on"`
	WarehouseID *uuid.UUID         `json:"warehouse_id"` // bỏ trống = kho trên đơn
	OnCredit    bool               `json:"on_credit"`
	DueOn       *string            `json:"due_on"`
	Notes       *string            `json:"notes"`
	Items       []ReceiveItemInput `json:"items"`
}

// Receive nhận hàng (một phần hoặc đủ) và tạo phiếu nhập đã xác nhận gắn với đơn.
// Nhận nhiều hơn số đặt được chấp nhận (nhà cung cấp giao dư), đơn chuyển sang Đã nhận đủ.
func (s *Service) Receive(ctx context.Context, farmID, userID, orderID uuid.UUID, in ReceiveInput) (*Purchase, error) {
	if !dbutil.ValidDate(in.ReceivedOn) {
		return nil, httpx.Validation("Ngày nhận không hợp lệ", map[string]string{"received_on": "invalid_date"})
	}
	if len(in.Items) == 0 {
		return nil, httpx.Validation("Chưa có dòng hàng nhận", map[string]string{"items": "required"})
	}
	pid := uuid.New()
	if in.ID != nil {
		pid = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := dbutil.ClaimID(ctx, tx, "purchases", farmID, pid)
		if err != nil || existed {
			return err
		}
		var status string
		var supplier, warehouse *uuid.UUID
		err = tx.QueryRow(ctx, `SELECT status, supplier_id, warehouse_id FROM purchase_orders WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL
			FOR UPDATE`, orderID, farmID).Scan(&status, &supplier, &warehouse)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		if status != OrderOrdered && status != OrderPartial {
			if status == OrderDraft {
				return httpx.Conflict("ORDER_DRAFT", "Đơn còn nháp. Hãy đánh dấu đã đặt trước khi nhận hàng")
			}
			return ErrOrderClosed
		}
		wh := in.WarehouseID
		if wh == nil {
			wh = warehouse
		}
		pin := PurchaseInput{ID: &pid, PurchasedOn: in.ReceivedOn, SupplierID: supplier, WarehouseID: wh, OnCredit: in.OnCredit,
			DueOn: in.DueOn, Notes: in.Notes, Confirm: true}
		if !in.OnCredit {
			pin.PaidOn = &in.ReceivedOn
		}
		for i, it := range in.Items {
			var product, unit uuid.UUID
			var price decimal.Decimal
			err := tx.QueryRow(ctx, `SELECT product_id, unit_id, unit_price FROM purchase_order_items WHERE id=$1 AND order_id=$2 AND deleted_at IS NULL`,
				it.OrderItemID, orderID).Scan(&product, &unit, &price)
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.Validation("Dòng hàng không thuộc đơn", map[string]string{"items." + itoa(i) + ".order_item_id": "not_found"})
			}
			if err != nil {
				return err
			}
			p := price.String()
			if it.UnitPrice != nil {
				p = *it.UnitPrice
			}
			oid := it.OrderItemID
			pin.Items = append(pin.Items, PurchaseItemInput{ProductID: product, Quantity: it.Quantity, UnitID: unit, UnitPrice: p,
				LotCode: it.LotCode, ExpiresOn: it.ExpiresOn, OrderItemID: &oid})
		}
		if err := pin.validate(); err != nil {
			return err
		}
		if err := resolveSupplier(ctx, tx, farmID, &pin); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO purchases (id, farm_id, purchased_on, supplier_id, supplier_name, paid_on, on_credit, due_on,
			notes, created_by, warehouse_id, order_id) VALUES ($1,$2,$3::date,$4,$5,$6::date,$7,$8::date,$9,$10,$11,$12)`,
			pid, farmID, pin.PurchasedOn, pin.SupplierID, pin.SupplierName, dbutil.NZ(pin.PaidOn), pin.OnCredit, dbutil.NZ(pin.DueOn),
			dbutil.NZ(pin.Notes), userID, pin.WarehouseID, orderID); err != nil {
			return err
		}
		if err := s.writePurchaseItems(ctx, tx, farmID, pid, pin.Items); err != nil {
			return err
		}
		if err := s.confirmPurchase(ctx, tx, farmID, pid); err != nil {
			return err
		}
		return refreshOrderStatus(ctx, tx, orderID)
	})
	if err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, pid)
}

// refreshOrderStatus đặt Đã nhận đủ khi mọi dòng đã nhận ≥ số đặt, ngược lại Nhận một phần / Đã đặt.
// Gọi lại khi hủy phiếu nhập của đơn.
func refreshOrderStatus(ctx context.Context, tx pgx.Tx, orderID uuid.UUID) error {
	_, err := tx.Exec(ctx, `WITH r AS (
			SELECT oi.id, oi.base_quantity, COALESCE(sum(pi.base_quantity) FILTER (WHERE p.status='CONFIRMED'), 0) AS got
			FROM purchase_order_items oi
			LEFT JOIN purchase_items pi ON pi.order_item_id=oi.id AND pi.deleted_at IS NULL
			LEFT JOIN purchases p ON p.id=pi.purchase_id AND p.deleted_at IS NULL
			WHERE oi.order_id=$1 AND oi.deleted_at IS NULL GROUP BY oi.id, oi.base_quantity
		)
		UPDATE purchase_orders SET status = CASE
			WHEN NOT EXISTS (SELECT 1 FROM r WHERE got < base_quantity) THEN 'RECEIVED'
			WHEN EXISTS (SELECT 1 FROM r WHERE got > 0) THEN 'PARTIAL'
			ELSE 'ORDERED' END
		WHERE id=$1 AND status IN ('ORDERED','PARTIAL','RECEIVED')`, orderID)
	return err
}

const orderCols = `o.id, o.supplier_id, s.name, o.ordered_on::text, o.expected_on::text, o.warehouse_id, w.name, o.status, o.total_vnd,
	o.notes, (o.status IN ('ORDERED','PARTIAL') AND o.expected_on < $2::date), o.version, o.created_at`

const orderFrom = ` FROM purchase_orders o LEFT JOIN suppliers s ON s.id=o.supplier_id LEFT JOIN warehouses w ON w.id=o.warehouse_id `

func scanOrder(r pgx.Row) (Order, error) {
	var o Order
	var overdue *bool
	err := r.Scan(&o.ID, &o.SupplierID, &o.SupplierName, &o.OrderedOn, &o.ExpectedOn, &o.WarehouseID, &o.WarehouseName, &o.Status,
		&o.TotalVND, &o.Notes, &overdue, &o.Version, &o.CreatedAt)
	o.Overdue = overdue != nil && *overdue
	o.Items = []OrderItem{}
	o.PurchaseIDs = []uuid.UUID{}
	return o, err
}

func (s *Service) GetOrder(ctx context.Context, farmID, id uuid.UUID) (*Order, error) {
	o, err := scanOrder(s.db.QueryRow(ctx, `SELECT `+orderCols+orderFrom+`WHERE o.id=$1 AND o.farm_id=$3 AND o.deleted_at IS NULL`,
		id, dbutil.Today(s.now()), farmID))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT oi.id, oi.product_id, p.name, oi.quantity, oi.unit_id, u.code, oi.base_quantity, oi.unit_price,
			oi.amount_vnd, COALESCE((SELECT sum(pi.base_quantity) FROM purchase_items pi JOIN purchases pu ON pu.id=pi.purchase_id
				WHERE pi.order_item_id=oi.id AND pi.deleted_at IS NULL AND pu.status='CONFIRMED' AND pu.deleted_at IS NULL), 0)
		FROM purchase_order_items oi JOIN products p ON p.id=oi.product_id JOIN units u ON u.id=oi.unit_id
		WHERE oi.order_id=$1 AND oi.deleted_at IS NULL ORDER BY oi.position`, id)
	if err != nil {
		return nil, err
	}
	o.Items, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (OrderItem, error) {
		var it OrderItem
		err := r.Scan(&it.ID, &it.ProductID, &it.ProductName, &it.Quantity, &it.UnitID, &it.UnitCode, &it.BaseQuantity, &it.UnitPrice,
			&it.AmountVND, &it.ReceivedBase)
		if err == nil && it.BaseQuantity.IsPositive() {
			// Còn phải nhận theo đơn vị của dòng đơn.
			left := it.BaseQuantity.Sub(it.ReceivedBase)
			if left.IsPositive() {
				it.Remaining = left.Mul(it.Quantity).Div(it.BaseQuantity).Round(3)
			}
		}
		return it, err
	})
	if err != nil {
		return nil, err
	}
	if o.Items == nil {
		o.Items = []OrderItem{}
	}
	prow, err := s.db.Query(ctx, `SELECT id FROM purchases WHERE order_id=$1 AND deleted_at IS NULL ORDER BY purchased_on, created_at`, id)
	if err != nil {
		return nil, err
	}
	o.PurchaseIDs, err = pgx.CollectRows(prow, pgx.RowTo[uuid.UUID])
	if o.PurchaseIDs == nil {
		o.PurchaseIDs = []uuid.UUID{}
	}
	return &o, err
}

// ListOrders: đơn đang chờ hàng trước (theo ngày dự kiến), rồi tới đơn đã xong.
func (s *Service) ListOrders(ctx context.Context, farmID uuid.UUID, status string) ([]Order, error) {
	rows, err := s.db.Query(ctx, `SELECT `+orderCols+orderFrom+`WHERE o.farm_id=$1 AND o.deleted_at IS NULL
		AND ($3 = '' OR o.status = $3 OR ($3 = 'OPEN' AND o.status IN ('DRAFT','ORDERED','PARTIAL')))
		ORDER BY (o.status IN ('DRAFT','ORDERED','PARTIAL')) DESC, o.expected_on NULLS LAST, o.ordered_on DESC LIMIT 100`,
		farmID, dbutil.Today(s.now()), status)
	if err != nil {
		return nil, err
	}
	out, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (Order, error) { return scanOrder(r) })
	if out == nil {
		out = []Order{}
	}
	return out, err
}
