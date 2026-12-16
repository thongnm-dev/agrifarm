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

var (
	ErrMergeSelf        = httpx.Validation("Không thể gộp sản phẩm vào chính nó", map[string]string{"into_id": "same"})
	ErrMergeUnit        = httpx.Conflict("UNIT_MISMATCH", "Hai sản phẩm có đơn vị gốc khác nhau nên không gộp được")
	ErrMergeConversion  = httpx.Conflict("CONVERSION_MISMATCH", "Hai sản phẩm có cùng đơn vị đóng gói nhưng hệ số quy đổi khác nhau")
	ErrMergeMerged      = httpx.Conflict("ALREADY_MERGED", "Sản phẩm đã được gộp trước đó")
	maxMergeChainLength = 8
)

// Canonical trả về sản phẩm đang dùng thay cho productID: nếu sản phẩm đã được gộp
// thì đi theo merged_into_id. Bản nháp tạo offline trước khi gộp vẫn lưu được.
func Canonical(ctx context.Context, q dbutil.Queryer, farmID, productID uuid.UUID) (uuid.UUID, error) {
	id := productID
	for range maxMergeChainLength {
		var next *uuid.UUID
		err := q.QueryRow(ctx, `SELECT merged_into_id FROM products WHERE id=$1 AND farm_id=$2`, id, farmID).Scan(&next)
		if errors.Is(err, pgx.ErrNoRows) {
			return id, nil // ToBase sẽ báo sản phẩm không tồn tại
		}
		if err != nil {
			return id, err
		}
		if next == nil {
			return id, nil
		}
		id = *next
	}
	return id, nil
}

// DuplicateGroup là nhóm sản phẩm trùng tên (sau khi bỏ dấu, chữ thường).
type DuplicateGroup struct {
	NormalizedName string    `json:"normalized_name"`
	Products       []Product `json:"products"`
}

func (s *Service) Duplicates(ctx context.Context, farmID uuid.UUID) ([]DuplicateGroup, error) {
	items, err := s.ListProducts(ctx, farmID, false)
	if err != nil {
		return nil, err
	}
	groups := map[string][]Product{}
	var order []string
	for _, p := range items {
		k := NormalizeName(p.Name)
		if _, ok := groups[k]; !ok {
			order = append(order, k)
		}
		groups[k] = append(groups[k], p)
	}
	out := []DuplicateGroup{}
	for _, k := range order {
		if len(groups[k]) > 1 {
			out = append(out, DuplicateGroup{NormalizedName: k, Products: groups[k]})
		}
	}
	return out, nil
}

type MergeInput struct {
	IntoID uuid.UUID `json:"into_id"`
}

// MergeProduct gộp sản phẩm nguồn vào sản phẩm đích: chuyển toàn bộ phiếu nhập,
// dòng vật tư của hoạt động và biến động kho sang đích, rồi tính lại giá bình quân.
// Sản phẩm nguồn được đánh dấu merged_into_id và ẩn khỏi danh sách; không xóa cứng
// để lịch sử và bản nháp offline còn tham chiếu được.
func (s *Service) MergeProduct(ctx context.Context, farmID, userID, sourceID uuid.UUID, in MergeInput) (*Product, error) {
	if in.IntoID == sourceID {
		return nil, ErrMergeSelf
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		type prod struct {
			baseUnit uuid.UUID
			merged   *uuid.UUID
			deleted  bool
		}
		load := func(id uuid.UUID) (prod, error) {
			var p prod
			err := tx.QueryRow(ctx, `SELECT base_unit_id, merged_into_id, deleted_at IS NOT NULL FROM products
				WHERE id=$1 AND farm_id=$2 FOR UPDATE`, id, farmID).Scan(&p.baseUnit, &p.merged, &p.deleted)
			if errors.Is(err, pgx.ErrNoRows) {
				return p, httpx.ErrNotFound
			}
			return p, err
		}
		// Khóa theo thứ tự id để hai lệnh gộp ngược chiều không bế tắc.
		first, second := sourceID, in.IntoID
		if second.String() < first.String() {
			first, second = second, first
		}
		a, err := load(first)
		if err != nil {
			return err
		}
		b, err := load(second)
		if err != nil {
			return err
		}
		src, dst := a, b
		if first != sourceID {
			src, dst = b, a
		}
		if src.merged != nil || src.deleted {
			return ErrMergeMerged
		}
		if dst.merged != nil || dst.deleted {
			return httpx.Validation("Sản phẩm đích không còn dùng được", map[string]string{"into_id": "merged"})
		}
		if src.baseUnit != dst.baseUnit {
			return ErrMergeUnit
		}

		// Quy đổi đóng gói: cùng đơn vị thì hệ số phải bằng nhau; đơn vị chỉ nguồn có thì chuyển sang đích.
		rows, err := tx.Query(ctx, `SELECT s.id, s.unit_id, s.factor_to_base, d.factor_to_base
			FROM unit_conversions s LEFT JOIN unit_conversions d
			  ON d.product_id=$2 AND d.unit_id=s.unit_id AND d.deleted_at IS NULL
			WHERE s.product_id=$1 AND s.deleted_at IS NULL`, sourceID, in.IntoID)
		if err != nil {
			return err
		}
		type conv struct {
			id     uuid.UUID
			src    decimal.Decimal
			dst    *decimal.Decimal
			unitID uuid.UUID
		}
		convs, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (conv, error) {
			var c conv
			err := r.Scan(&c.id, &c.unitID, &c.src, &c.dst)
			return c, err
		})
		if err != nil {
			return err
		}
		for _, c := range convs {
			if c.dst != nil && !c.dst.Equal(c.src) {
				return ErrMergeConversion
			}
		}
		for _, c := range convs {
			var err error
			if c.dst != nil {
				_, err = tx.Exec(ctx, `UPDATE unit_conversions SET deleted_at=now() WHERE id=$1`, c.id)
			} else {
				_, err = tx.Exec(ctx, `UPDATE unit_conversions SET product_id=$2 WHERE id=$1`, c.id, in.IntoID)
			}
			if err != nil {
				return err
			}
		}

		// Thông tin thuốc BVTV: giữ của đích, chỉ lấy của nguồn khi đích chưa có.
		if _, err := tx.Exec(ctx, `INSERT INTO pesticide_infos (product_id, farm_id, active_ingredient, formulation, phi_days, registration_no)
			SELECT $2, farm_id, active_ingredient, formulation, phi_days, registration_no FROM pesticide_infos
			WHERE product_id=$1 AND deleted_at IS NULL
			ON CONFLICT (product_id) DO NOTHING`, sourceID, in.IntoID); err != nil {
			return err
		}

		for _, table := range []string{"purchase_items", "activity_products", "inventory_transactions"} {
			if _, err := tx.Exec(ctx, `UPDATE `+pgx.Identifier{table}.Sanitize()+` SET product_id=$2
				WHERE product_id=$1 AND farm_id=$3`, sourceID, in.IntoID, farmID); err != nil {
				return err
			}
		}
		if _, err := tx.Exec(ctx, `UPDATE products SET merged_into_id=$2, archived_at=now(), deleted_at=now()
			WHERE id=$1`, sourceID, in.IntoID); err != nil {
			return err
		}
		if _, err := RecostProduct(ctx, tx, farmID, in.IntoID); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'MERGE','product',$3, jsonb_build_object('into_id', $4::text))`, farmID, userID, sourceID, in.IntoID)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.GetProduct(ctx, farmID, in.IntoID)
}
