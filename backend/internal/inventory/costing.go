package inventory

import (
	"context"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"
)

// Movement là một biến động kho theo đơn vị gốc. Qty có dấu: nhập dương, xuất âm.
type Movement struct {
	ID       uuid.UUID
	Type     string // OPENING, RECEIPT, ISSUE, ADJUSTMENT, TRANSFER (bỏ qua khi tính giá)
	Qty      decimal.Decimal
	UnitCost *decimal.Decimal
	Amount   *decimal.Decimal
	// Locked = thuộc mùa vụ đã chốt: giữ nguyên giá đã ghi (ADR-017 quy tắc 9).
	Locked bool
}

func isInbound(t string) bool { return t == "OPENING" || t == "RECEIPT" }

// Result là trạng thái kho sau khi tính lại.
type Result struct {
	Qty     decimal.Decimal
	AvgCost decimal.Decimal
	Value   decimal.Decimal
	// Changed là các biến động xuất/điều chỉnh có giá thay đổi.
	Changed []Movement
}

var (
	costPlaces int32 = 4 // đơn giá NUMERIC(18,4)
	zero             = decimal.Zero
)

// Recost tính lại giá xuất kho theo bình quân gia quyền di động (ADR-017).
// Biến động phải được sắp theo ngày, nhập trước xuất trong cùng ngày, rồi theo thời điểm tạo.
// Nhập kho thay đổi giá bình quân; xuất và điều chỉnh lấy giá bình quân tại thời điểm đó.
// Khi xuất lúc chưa có phiếu nhập nào trước đó (tồn âm vì chưa nhập phiếu mua), tạm lấy
// đơn giá của lần nhập sớm nhất phía sau; nếu chưa có lần nhập nào thì giá = 0.
func Recost(moves []Movement) Result {
	var fallback decimal.Decimal
	for _, m := range moves {
		if isInbound(m.Type) && m.Qty.IsPositive() && m.Amount != nil {
			fallback = m.Amount.Div(m.Qty).Round(costPlaces)
			break
		}
	}
	qty, avg := zero, zero
	hasInbound := false
	var changed []Movement
	for _, m := range moves {
		if m.Type == "TRANSFER" {
			continue // chuyển kho không đổi tồn cả trang trại và giá bình quân
		}
		if isInbound(m.Type) {
			amount := zero
			if m.Amount != nil {
				amount = *m.Amount
			}
			if qty.IsPositive() {
				avg = qty.Mul(avg).Add(amount).Div(qty.Add(m.Qty)).Round(costPlaces)
			} else if m.Qty.IsPositive() {
				avg = amount.Div(m.Qty).Round(costPlaces)
			}
			qty = qty.Add(m.Qty)
			hasInbound = true
			continue
		}
		cost := avg
		if !hasInbound {
			cost = fallback
		}
		if m.Locked && m.UnitCost != nil {
			cost = *m.UnitCost
		}
		amount := m.Qty.Abs().Mul(cost).Round(0)
		if m.Type == "ADJUSTMENT" && m.Qty.IsNegative() {
			amount = amount.Neg()
		}
		if !m.Locked && (m.UnitCost == nil || !m.UnitCost.Equal(cost) || m.Amount == nil || !m.Amount.Equal(amount)) {
			c, a := cost, amount
			m.UnitCost, m.Amount = &c, &a
			changed = append(changed, m)
		}
		qty = qty.Add(m.Qty)
	}
	value := zero
	if qty.IsPositive() {
		value = qty.Mul(avg).Round(0)
	}
	return Result{Qty: qty, AvgCost: avg, Value: value, Changed: changed}
}

const movementOrder = `ORDER BY it.occurred_on,
	CASE it.txn_type WHEN 'OPENING' THEN 0 WHEN 'RECEIPT' THEN 1 WHEN 'ADJUSTMENT' THEN 2 ELSE 3 END, it.created_at, it.id`

// loadMovements đọc biến động của một sản phẩm, có thể dừng ở một ngày (asOf).
func loadMovements(ctx context.Context, q interface {
	Query(context.Context, string, ...any) (pgx.Rows, error)
}, farmID, productID uuid.UUID, asOf *string) ([]Movement, error) {
	rows, err := q.Query(ctx, `SELECT it.id, it.txn_type, it.base_quantity, it.unit_cost, it.amount_vnd,
		COALESCE(cc.status <> 'OPEN', false)
		FROM inventory_transactions it LEFT JOIN crop_cycles cc ON cc.id = it.crop_cycle_id
		WHERE it.farm_id=$1 AND it.product_id=$2 AND it.deleted_at IS NULL AND it.txn_type <> 'TRANSFER'
		AND ($3::date IS NULL OR it.occurred_on <= $3::date) `+movementOrder, farmID, productID, asOf)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Movement, error) {
		var m Movement
		err := r.Scan(&m.ID, &m.Type, &m.Qty, &m.UnitCost, &m.Amount, &m.Locked)
		return m, err
	})
}

// RecostProduct tính lại toàn bộ giá xuất của một sản phẩm và cập nhật chi phí vật tư
// tương ứng trong sổ thu chi. Gọi trong transaction sau mỗi thay đổi kho.
func RecostProduct(ctx context.Context, tx pgx.Tx, farmID, productID uuid.UUID) (Result, error) {
	// Khóa theo sản phẩm để hai giao dịch không tính chồng lên nhau.
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended($1::text, 0))`, productID); err != nil {
		return Result{}, err
	}
	moves, err := loadMovements(ctx, tx, farmID, productID, nil)
	if err != nil {
		return Result{}, err
	}
	res := Recost(moves)
	for _, m := range res.Changed {
		if _, err := tx.Exec(ctx, `UPDATE inventory_transactions SET unit_cost=$2, amount_vnd=$3 WHERE id=$1`,
			m.ID, m.UnitCost, m.Amount); err != nil {
			return res, err
		}
		if m.Type == "ISSUE" {
			if _, err := tx.Exec(ctx, `UPDATE financial_transactions SET amount_vnd=$2
				WHERE source_type='inventory_txn' AND source_id=$1 AND deleted_at IS NULL AND amount_vnd <> $2`,
				m.ID, m.Amount); err != nil {
				return res, err
			}
		}
	}
	return res, nil
}
