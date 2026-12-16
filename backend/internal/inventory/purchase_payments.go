package inventory

import (
	"context"
	"errors"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type SupplierPaymentInput struct {
	ID        *uuid.UUID `json:"id"`
	PaidOn    string     `json:"paid_on"`
	AmountVND string     `json:"amount_vnd"`
	Method    *string    `json:"method"`
	Notes     *string    `json:"notes"`
}

func (p *SupplierPaymentInput) validate() (decimal.Decimal, error) {
	d := map[string]string{}
	if !dbutil.ValidDate(p.PaidOn) {
		d["paid_on"] = "invalid_date"
	}
	amt, ok := dbutil.ParsePositive(p.AmountVND)
	if !ok {
		d["amount_vnd"] = "invalid_number"
	}
	if len(d) > 0 {
		return decimal.Zero, httpx.Validation("Thông tin trả tiền chưa hợp lệ", d)
	}
	return dbutil.RoundVND(amt), nil
}

// AddSupplierPayment ghi một lần trả tiền cho phiếu nhập mua chịu. Không trả vượt số còn nợ.
func (s *Service) AddSupplierPayment(ctx context.Context, farmID, purchaseID uuid.UUID, in SupplierPaymentInput) (*Purchase, error) {
	amt, err := in.validate()
	if err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	err = database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		var status string
		var onCredit bool
		var total decimal.Decimal
		err := tx.QueryRow(ctx, `SELECT status, on_credit, total_vnd FROM purchases WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL FOR UPDATE`,
			purchaseID, farmID).Scan(&status, &onCredit, &total)
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.ErrNotFound
		}
		if err != nil {
			return err
		}
		existed, err := dbutil.ClaimID(ctx, tx, "supplier_payments", farmID, id)
		if err != nil || existed {
			return err
		}
		if status != "CONFIRMED" || !onCredit {
			return ErrNotOnCredit
		}
		var paid decimal.Decimal
		if err := tx.QueryRow(ctx, `SELECT COALESCE(sum(amount_vnd),0) FROM supplier_payments WHERE purchase_id=$1 AND deleted_at IS NULL`,
			purchaseID).Scan(&paid); err != nil {
			return err
		}
		if paid.Add(amt).GreaterThan(total) {
			return ErrOverpaid
		}
		_, err = tx.Exec(ctx, `INSERT INTO supplier_payments (id, farm_id, purchase_id, paid_on, amount_vnd, method, notes)
			VALUES ($1,$2,$3,$4::date,$5,$6,$7)`, id, farmID, purchaseID, in.PaidOn, amt, dbutil.NZ(in.Method), dbutil.NZ(in.Notes))
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetPurchase(ctx, farmID, purchaseID)
}

// DeleteSupplierPayment xóa một lần trả tiền ghi nhầm.
func (s *Service) DeleteSupplierPayment(ctx context.Context, farmID, purchaseID, paymentID uuid.UUID) (*Purchase, error) {
	tag, err := s.db.Exec(ctx, `UPDATE supplier_payments SET deleted_at=now() WHERE id=$1 AND purchase_id=$2 AND farm_id=$3 AND deleted_at IS NULL`,
		paymentID, purchaseID, farmID)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		return nil, httpx.ErrNotFound
	}
	return s.GetPurchase(ctx, farmID, purchaseID)
}
