package inventory

import (
	"context"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type TransferItemInput struct {
	ProductID uuid.UUID  `json:"product_id"`
	Quantity  string     `json:"quantity"` // theo đơn vị gốc
	LotID     *uuid.UUID `json:"lot_id"`
}

type TransferInput struct {
	ID              *uuid.UUID          `json:"id"`
	TransferredOn   string              `json:"transferred_on"`
	FromWarehouseID uuid.UUID           `json:"from_warehouse_id"`
	ToWarehouseID   uuid.UUID           `json:"to_warehouse_id"`
	Notes           *string             `json:"notes"`
	Items           []TransferItemInput `json:"items"`
}

type Transfer struct {
	ID    uuid.UUID      `json:"id"`
	Items []MovementView `json:"items"`
}

// Transfer chuyển hàng giữa hai kho: mỗi dòng là cặp biến động TRANSFER (-kho đi, +kho đến) cùng transfer_id.
// Không đổi tồn cả trang trại nên không tính lại giá. Không cho chuyển quá số đang có ở kho đi.
func (s *Service) Transfer(ctx context.Context, farmID uuid.UUID, in TransferInput) (*Transfer, error) {
	d := map[string]string{}
	if !dbutil.ValidDate(in.TransferredOn) {
		d["transferred_on"] = "invalid_date"
	}
	if in.FromWarehouseID == in.ToWarehouseID {
		d["to_warehouse_id"] = "same_as_from"
	}
	if len(in.Items) == 0 {
		d["items"] = "required"
	}
	qtys := make([]decimal.Decimal, len(in.Items))
	for i, it := range in.Items {
		q, ok := dbutil.ParsePositive(it.Quantity)
		if !ok {
			d["items."+itoa(i)+".quantity"] = "invalid_number"
		}
		qtys[i] = q.Round(3)
	}
	if len(d) > 0 {
		return nil, httpx.Validation("Phiếu chuyển kho chưa hợp lệ", d)
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var exists bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM inventory_transactions WHERE farm_id=$1 AND transfer_id=$2)`, farmID, id).
			Scan(&exists); err != nil || exists {
			return err // gửi lại cùng id: đã ghi
		}
		for _, wh := range []struct {
			id    uuid.UUID
			field string
		}{{in.FromWarehouseID, "from_warehouse_id"}, {in.ToWarehouseID, "to_warehouse_id"}} {
			if err := checkWarehouse(ctx, tx, farmID, &wh.id, wh.field); err != nil {
				return err
			}
		}
		for i, it := range in.Items {
			pid, err := Canonical(ctx, tx, farmID, it.ProductID)
			if err != nil {
				return err
			}
			// Khóa theo sản phẩm như khi tính giá để hai lần chuyển không cùng vượt tồn.
			if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended($1::text, 0))`, pid); err != nil {
				return err
			}
			have, err := warehouseQty(ctx, tx, farmID, pid, in.FromWarehouseID, nil)
			if err != nil {
				return err
			}
			if it.LotID != nil {
				lots, err := s.lotsIn(ctx, tx, farmID, pid, in.FromWarehouseID)
				if err != nil {
					return err
				}
				lotQty, ok := lots[*it.LotID]
				if !ok {
					return httpx.Validation("Lô không có trong kho đi", map[string]string{"items." + itoa(i) + ".lot_id": "not_found"})
				}
				have = decimal.Min(have, lotQty)
			}
			if qtys[i].GreaterThan(have) {
				return ErrInsufficientStock
			}
			for _, leg := range []struct {
				wh  uuid.UUID
				qty decimal.Decimal
			}{{in.FromWarehouseID, qtys[i].Neg()}, {in.ToWarehouseID, qtys[i]}} {
				if _, err := tx.Exec(ctx, `INSERT INTO inventory_transactions (id, farm_id, product_id, txn_type, occurred_on, base_quantity,
					source_type, warehouse_id, lot_id, transfer_id, reason) VALUES ($1,$2,$3,'TRANSFER',$4::date,$5,'stock_transfer',$6,$7,$8,$9)`,
					uuid.New(), farmID, pid, in.TransferredOn, leg.qty, leg.wh, it.LotID, id, dbutil.NZ(in.Notes)); err != nil {
					return err
				}
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT it.id, it.txn_type, it.occurred_on::text, it.base_quantity, it.unit_cost, it.amount_vnd,
		it.orchard_id, NULL::text, it.source_type, it.source_id, it.reason, it.created_at, it.warehouse_id, w.name, l.lot_code, l.expires_on::text
		FROM inventory_transactions it LEFT JOIN warehouses w ON w.id=it.warehouse_id LEFT JOIN product_lots l ON l.id=it.lot_id
		WHERE it.farm_id=$1 AND it.transfer_id=$2 ORDER BY it.created_at, it.base_quantity`, farmID, id)
	if err != nil {
		return nil, err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[MovementView])
	return &Transfer{ID: id, Items: items}, err
}

// lotsIn: số còn lại của từng lô của một sản phẩm trong một kho (đã trừ FEFO phần xuất không ghi lô).
func (s *Service) lotsIn(ctx context.Context, tx pgx.Tx, farmID, productID, warehouseID uuid.UUID) (map[uuid.UUID]decimal.Decimal, error) {
	rows, err := tx.Query(ctx, `SELECT it.lot_id, l.expires_on::text, sum(it.base_quantity) FILTER (WHERE it.lot_id IS NOT NULL),
			sum(it.base_quantity) FILTER (WHERE it.lot_id IS NULL AND it.base_quantity > 0),
			-sum(it.base_quantity) FILTER (WHERE it.lot_id IS NULL AND it.base_quantity < 0)
		FROM inventory_transactions it LEFT JOIN product_lots l ON l.id=it.lot_id
		WHERE it.farm_id=$1 AND it.product_id=$2 AND it.deleted_at IS NULL AND `+whFilter("$3")+`
		GROUP BY it.lot_id, l.expires_on`, farmID, productID, warehouseID)
	if err != nil {
		return nil, err
	}
	var lots []LotFlow
	untracked, out := decimal.Zero, decimal.Zero
	for rows.Next() {
		var lot *uuid.UUID
		var exp *string
		var lq, in, o *decimal.Decimal
		if err := rows.Scan(&lot, &exp, &lq, &in, &o); err != nil {
			rows.Close()
			return nil, err
		}
		if lot != nil {
			lots = append(lots, LotFlow{LotID: *lot, ExpiresOn: exp, Qty: *lq})
			continue
		}
		if in != nil {
			untracked = *in
		}
		if o != nil {
			out = *o
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	left, _ := AllocateFEFO(lots, untracked, out)
	res := map[uuid.UUID]decimal.Decimal{}
	for i, l := range lots {
		res[l.LotID] = left[i]
	}
	return res, nil
}
