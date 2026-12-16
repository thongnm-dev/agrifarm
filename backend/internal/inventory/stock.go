package inventory

import (
	"context"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// StockOverview phục vụ WF-12: tồn từng sản phẩm, tổng giá trị tồn, mặt hàng âm đưa lên đầu.
type StockOverview struct {
	WarehouseID   *uuid.UUID      `json:"warehouse_id"` // nil = cả trang trại
	TotalValue    decimal.Decimal `json:"total_value"`
	NegativeCount int             `json:"negative_count"`
	Items         []Product       `json:"items"`
}

// Stock: tồn cả trang trại, hoặc của một kho (số lượng theo kho, giá trị theo giá bình quân chung).
func (s *Service) Stock(ctx context.Context, farmID uuid.UUID, warehouseID *uuid.UUID) (*StockOverview, error) {
	items, err := s.ListProducts(ctx, farmID, false)
	if err != nil {
		return nil, err
	}
	out := StockOverview{TotalValue: decimal.Zero, WarehouseID: warehouseID}
	if warehouseID != nil {
		if _, err := s.GetWarehouse(ctx, farmID, *warehouseID); err != nil {
			return nil, err
		}
		rows, err := s.db.Query(ctx, `SELECT it.product_id, sum(it.base_quantity) FROM inventory_transactions it
			WHERE it.farm_id=$1 AND it.deleted_at IS NULL AND `+whFilter("$2")+` GROUP BY it.product_id`, farmID, *warehouseID)
		if err != nil {
			return nil, err
		}
		qty := map[uuid.UUID]decimal.Decimal{}
		for rows.Next() {
			var id uuid.UUID
			var q decimal.Decimal
			if err := rows.Scan(&id, &q); err != nil {
				rows.Close()
				return nil, err
			}
			qty[id] = q
		}
		rows.Close()
		if err := rows.Err(); err != nil {
			return nil, err
		}
		kept := items[:0]
		for _, p := range items {
			q, ok := qty[p.ID]
			if !ok || q.IsZero() {
				continue
			}
			p.StockQty = q
			p.StockValue = decimal.Zero
			if q.IsPositive() {
				p.StockValue = q.Mul(p.AvgCost).Round(0)
			}
			kept = append(kept, p)
		}
		items = kept
	}
	var neg, rest []Product
	for _, p := range items {
		out.TotalValue = out.TotalValue.Add(p.StockValue)
		if p.StockQty.IsNegative() {
			neg = append(neg, p)
		} else {
			rest = append(rest, p)
		}
	}
	out.NegativeCount = len(neg)
	out.Items = append(neg, rest...)
	if out.Items == nil {
		out.Items = []Product{}
	}
	return &out, nil
}

type MovementView struct {
	ID            uuid.UUID        `json:"id"`
	Type          string           `json:"type"`
	OccurredOn    string           `json:"occurred_on"`
	Quantity      decimal.Decimal  `json:"base_quantity"`
	UnitCost      *decimal.Decimal `json:"unit_cost"`
	AmountVND     *decimal.Decimal `json:"amount_vnd"`
	OrchardID     *uuid.UUID       `json:"orchard_id"`
	OrchardName   *string          `json:"orchard_name"`
	SourceType    *string          `json:"source_type"`
	SourceID      *uuid.UUID       `json:"source_id"`
	Reason        *string          `json:"reason"`
	CreatedAt     time.Time        `json:"created_at"`
	WarehouseID   *uuid.UUID       `json:"warehouse_id"`
	WarehouseName *string          `json:"warehouse_name"`
	LotCode       *string          `json:"lot_code"`
	ExpiresOn     *string          `json:"expires_on"`
}

// Movements: lịch sử biến động của sản phẩm (WF-12, WF-22), mới nhất trước.
func (s *Service) Movements(ctx context.Context, farmID, productID uuid.UUID) ([]MovementView, error) {
	if err := dbutil.EnsureInFarm(ctx, s.db, "products", farmID, productID, "product_id"); err != nil {
		return nil, httpx.ErrNotFound
	}
	rows, err := s.db.Query(ctx, `SELECT it.id, it.txn_type, it.occurred_on::text, it.base_quantity, it.unit_cost, it.amount_vnd,
		it.orchard_id, o.name, it.source_type, it.source_id, it.reason, it.created_at,
		COALESCE(it.warehouse_id, dw.id), COALESCE(w.name, dw.name), l.lot_code, l.expires_on::text
		FROM inventory_transactions it LEFT JOIN orchards o ON o.id = it.orchard_id
		LEFT JOIN warehouses w ON w.id = it.warehouse_id
		LEFT JOIN warehouses dw ON dw.farm_id = it.farm_id AND dw.is_default AND dw.deleted_at IS NULL
		LEFT JOIN product_lots l ON l.id = it.lot_id
		WHERE it.farm_id=$1 AND it.product_id=$2 AND it.deleted_at IS NULL
		ORDER BY it.occurred_on DESC, it.created_at DESC LIMIT 200`, farmID, productID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[MovementView])
}

type StockCountInput struct {
	ProductID       uuid.UUID  `json:"product_id"`
	WarehouseID     *uuid.UUID `json:"warehouse_id"` // nil = kho chung
	CountedOn       string     `json:"counted_on"`
	CountedQuantity string     `json:"counted_quantity"` // theo đơn vị gốc
	Reason          string     `json:"reason"`
}

// StockCount ghi kiểm kê: chênh lệch so với tồn tính ra thành bút toán điều chỉnh kèm lý do.
func (s *Service) StockCount(ctx context.Context, farmID uuid.UUID, in StockCountInput) (*MovementView, error) {
	d := map[string]string{}
	if !dbutil.ValidDate(in.CountedOn) {
		d["counted_on"] = "invalid_date"
	}
	counted, err := decimal.NewFromString(strings.TrimSpace(in.CountedQuantity))
	if err != nil || counted.IsNegative() {
		d["counted_quantity"] = "invalid_number"
	}
	if strings.TrimSpace(in.Reason) == "" {
		d["reason"] = "required"
	}
	if len(d) > 0 {
		return nil, httpx.Validation("Phiếu kiểm kê chưa hợp lệ", d)
	}
	var txnID uuid.UUID
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if err := dbutil.EnsureInFarm(ctx, tx, "products", farmID, in.ProductID, "product_id"); err != nil {
			return err
		}
		if err := checkWarehouse(ctx, tx, farmID, in.WarehouseID, "warehouse_id"); err != nil {
			return err
		}
		wh := in.WarehouseID
		if wh == nil {
			def, err := defaultWarehouse(ctx, tx, farmID)
			if err != nil {
				return err
			}
			wh = &def
		}
		// Kiểm kê theo từng kho: so với tồn của kho đó tới ngày đếm.
		have, err := warehouseQty(ctx, tx, farmID, in.ProductID, *wh, &in.CountedOn)
		if err != nil {
			return err
		}
		diff := counted.Sub(have)
		if diff.IsZero() {
			return httpx.Validation("Số đếm khớp với tồn kho, không cần điều chỉnh", map[string]string{"counted_quantity": "no_difference"})
		}
		txnID = uuid.New()
		if _, err := tx.Exec(ctx, `INSERT INTO inventory_transactions (id, farm_id, product_id, txn_type, occurred_on, base_quantity, reason, source_type,
			warehouse_id) VALUES ($1,$2,$3,'ADJUSTMENT',$4::date,$5,$6,'stock_count',$7)`, txnID, farmID, in.ProductID, in.CountedOn, diff,
			strings.TrimSpace(in.Reason), wh); err != nil {
			return err
		}
		_, err = RecostProduct(ctx, tx, farmID, in.ProductID)
		return err
	})
	if err != nil {
		return nil, err
	}
	var m MovementView
	err = s.db.QueryRow(ctx, `SELECT it.id, it.txn_type, it.occurred_on::text, it.base_quantity, it.unit_cost, it.amount_vnd,
		it.orchard_id, NULL::text, it.source_type, it.source_id, it.reason, it.created_at, it.warehouse_id, w.name
		FROM inventory_transactions it LEFT JOIN warehouses w ON w.id=it.warehouse_id WHERE it.id=$1`, txnID).
		Scan(&m.ID, &m.Type, &m.OccurredOn, &m.Quantity, &m.UnitCost, &m.AmountVND, &m.OrchardID, &m.OrchardName, &m.SourceType, &m.SourceID,
			&m.Reason, &m.CreatedAt, &m.WarehouseID, &m.WarehouseName)
	return &m, err
}
