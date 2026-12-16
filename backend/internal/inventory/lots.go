package inventory

import (
	"context"
	"errors"
	"sort"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
)

// Lô hàng và hạn dùng (Phase 2). Phiếu nhập ghi mã lô/hạn dùng; xuất dùng trong nhật ký không chọn lô
// mà được trừ theo FEFO (hết hạn trước xuất trước) khi tính số còn lại, nên luồng ghi nhật ký không đổi.

// findOrCreateLot trả lô theo (sản phẩm, mã lô, hạn dùng); nil nếu không có mã lô lẫn hạn dùng.
func findOrCreateLot(ctx context.Context, tx pgx.Tx, farmID, productID uuid.UUID, code, expires *string) (*uuid.UUID, error) {
	code, expires = dbutil.NZ(code), dbutil.NZ(expires)
	if code == nil && expires == nil {
		return nil, nil
	}
	var id uuid.UUID
	err := tx.QueryRow(ctx, `SELECT id FROM product_lots WHERE product_id=$1 AND COALESCE(lot_code,'')=COALESCE($2,'')
		AND COALESCE(expires_on,'9999-12-31')=COALESCE($3::date,'9999-12-31') AND deleted_at IS NULL`, productID, code, expires).Scan(&id)
	if err == nil {
		return &id, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return nil, err
	}
	id = uuid.New()
	_, err = tx.Exec(ctx, `INSERT INTO product_lots (id, farm_id, product_id, lot_code, expires_on) VALUES ($1,$2,$3,$4,$5::date)`,
		id, farmID, productID, code, expires)
	return &id, err
}

// LotFlow là tổng biến động có ghi lô của một lô trong một kho.
type LotFlow struct {
	LotID     uuid.UUID
	ExpiresOn *string
	Qty       decimal.Decimal // nhập lô trừ xuất/chuyển có chỉ định lô
}

// AllocateFEFO trừ phần xuất không ghi lô vào các lô theo hạn dùng sớm nhất trước (lô không có hạn dùng sau cùng),
// rồi tới phần hàng không ghi lô. untracked là tổng nhập/điều chỉnh không ghi lô, outflow là tổng xuất không ghi lô (số dương).
// Trả số còn lại của từng lô (thứ tự như đầu vào) và phần không ghi lô còn lại (có thể âm khi tồn âm).
func AllocateFEFO(lots []LotFlow, untracked, outflow decimal.Decimal) ([]decimal.Decimal, decimal.Decimal) {
	order := make([]int, len(lots))
	for i := range order {
		order[i] = i
	}
	sort.SliceStable(order, func(a, b int) bool {
		ea, eb := lots[order[a]].ExpiresOn, lots[order[b]].ExpiresOn
		switch {
		case ea == nil:
			return false
		case eb == nil:
			return true
		}
		return *ea < *eb
	})
	left := make([]decimal.Decimal, len(lots))
	for i, l := range lots {
		left[i] = l.Qty
	}
	for _, i := range order {
		if !outflow.IsPositive() {
			break
		}
		if left[i].IsPositive() {
			take := decimal.Min(left[i], outflow)
			left[i] = left[i].Sub(take)
			outflow = outflow.Sub(take)
		}
	}
	return left, untracked.Sub(outflow)
}

type LotBalance struct {
	LotID         uuid.UUID       `json:"lot_id"`
	ProductID     uuid.UUID       `json:"product_id"`
	ProductName   string          `json:"product_name"`
	BaseUnitCode  string          `json:"base_unit_code"`
	WarehouseID   uuid.UUID       `json:"warehouse_id"`
	WarehouseName string          `json:"warehouse_name"`
	LotCode       *string         `json:"lot_code"`
	ExpiresOn     *string         `json:"expires_on"`
	Quantity      decimal.Decimal `json:"quantity"`
	DaysLeft      *int            `json:"days_left"` // âm = đã hết hạn
}

type LotFilter struct {
	WarehouseID  *uuid.UUID
	ProductID    *uuid.UUID
	ExpiringDays *int // chỉ lô có hạn dùng trong N ngày tới (kể cả đã hết hạn)
}

// Lots liệt kê các lô còn hàng theo kho, hạn gần nhất trước.
func (s *Service) Lots(ctx context.Context, farmID uuid.UUID, f LotFilter) ([]LotBalance, error) {
	rows, err := s.db.Query(ctx, `WITH m AS (
			SELECT it.product_id, it.lot_id, it.base_quantity AS qty,
				COALESCE(it.warehouse_id, (SELECT id FROM warehouses WHERE farm_id=it.farm_id AND is_default AND deleted_at IS NULL)) AS wh
			FROM inventory_transactions it
			WHERE it.farm_id=$1 AND it.deleted_at IS NULL AND ($3::uuid IS NULL OR it.product_id=$3)
		)
		SELECT m.product_id, m.wh, m.lot_id, l.expires_on::text,
			sum(m.qty) FILTER (WHERE m.lot_id IS NOT NULL),
			sum(m.qty) FILTER (WHERE m.lot_id IS NULL AND m.qty > 0),
			-sum(m.qty) FILTER (WHERE m.lot_id IS NULL AND m.qty < 0)
		FROM m LEFT JOIN product_lots l ON l.id=m.lot_id
		WHERE ($2::uuid IS NULL OR m.wh=$2)
		GROUP BY m.product_id, m.wh, m.lot_id, l.expires_on
		ORDER BY m.product_id, m.wh`, farmID, f.WarehouseID, f.ProductID)
	if err != nil {
		return nil, err
	}
	type key struct{ product, wh uuid.UUID }
	type group struct {
		lots           []LotFlow
		untracked, out decimal.Decimal
	}
	groups := map[key]*group{}
	var keys []key
	for rows.Next() {
		var k key
		var lot *uuid.UUID
		var exp *string
		var lotQty, in, out *decimal.Decimal
		if err := rows.Scan(&k.product, &k.wh, &lot, &exp, &lotQty, &in, &out); err != nil {
			rows.Close()
			return nil, err
		}
		g := groups[k]
		if g == nil {
			g = &group{}
			groups[k] = g
			keys = append(keys, k)
		}
		if lot != nil {
			g.lots = append(g.lots, LotFlow{LotID: *lot, ExpiresOn: exp, Qty: *lotQty})
			continue
		}
		if in != nil {
			g.untracked = g.untracked.Add(*in)
		}
		if out != nil {
			g.out = g.out.Add(*out)
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	remaining := map[[2]uuid.UUID]decimal.Decimal{} // (lot, warehouse) → còn lại
	var lotIDs []uuid.UUID
	for _, k := range keys {
		g := groups[k]
		left, _ := AllocateFEFO(g.lots, g.untracked, g.out)
		for i, l := range g.lots {
			if left[i].IsPositive() {
				remaining[[2]uuid.UUID{l.LotID, k.wh}] = left[i]
				lotIDs = append(lotIDs, l.LotID)
			}
		}
	}
	out := []LotBalance{}
	if len(lotIDs) == 0 {
		return out, nil
	}
	info, err := s.db.Query(ctx, `SELECT l.id, l.product_id, p.name, u.code, l.lot_code, l.expires_on::text
		FROM product_lots l JOIN products p ON p.id=l.product_id JOIN units u ON u.id=p.base_unit_id
		WHERE l.id = ANY($1)`, lotIDs)
	if err != nil {
		return nil, err
	}
	type lotInfo struct {
		product      uuid.UUID
		name, unit   string
		code, expiry *string
	}
	byLot := map[uuid.UUID]lotInfo{}
	for info.Next() {
		var id uuid.UUID
		var li lotInfo
		if err := info.Scan(&id, &li.product, &li.name, &li.unit, &li.code, &li.expiry); err != nil {
			info.Close()
			return nil, err
		}
		byLot[id] = li
	}
	info.Close()
	whs, err := s.Warehouses(ctx, farmID)
	if err != nil {
		return nil, err
	}
	whName := map[uuid.UUID]string{}
	for _, w := range whs {
		whName[w.ID] = w.Name
	}
	today, _ := time.ParseInLocation(time.DateOnly, dbutil.Today(s.now()), dbutil.VNLocation)
	for k, qty := range remaining {
		li := byLot[k[0]]
		b := LotBalance{LotID: k[0], ProductID: li.product, ProductName: li.name, BaseUnitCode: li.unit, WarehouseID: k[1],
			WarehouseName: whName[k[1]], LotCode: li.code, ExpiresOn: li.expiry, Quantity: qty}
		if li.expiry != nil {
			if d, err := time.ParseInLocation(time.DateOnly, *li.expiry, dbutil.VNLocation); err == nil {
				days := int(d.Sub(today).Hours() / 24)
				b.DaysLeft = &days
			}
		}
		if f.ExpiringDays != nil && (b.DaysLeft == nil || *b.DaysLeft > *f.ExpiringDays) {
			continue
		}
		out = append(out, b)
	}
	sort.Slice(out, func(i, j int) bool {
		a, b := out[i], out[j]
		if (a.ExpiresOn == nil) != (b.ExpiresOn == nil) {
			return a.ExpiresOn != nil
		}
		if a.ExpiresOn != nil && *a.ExpiresOn != *b.ExpiresOn {
			return *a.ExpiresOn < *b.ExpiresOn
		}
		if a.ProductName != b.ProductName {
			return strings.Compare(a.ProductName, b.ProductName) < 0
		}
		return a.WarehouseName < b.WarehouseName
	})
	return out, nil
}
