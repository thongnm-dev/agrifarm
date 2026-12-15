package inventory

import (
	"context"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Mã đơn vị hệ thống (migration 00001).
var systemUnitIDs = map[string]uuid.UUID{
	"g":   uuid.MustParse("00000000-0000-0000-0001-000000000001"),
	"kg":  uuid.MustParse("00000000-0000-0000-0001-000000000002"),
	"ml":  uuid.MustParse("00000000-0000-0000-0001-000000000005"),
	"cai": uuid.MustParse("00000000-0000-0000-0001-00000000000b"),
}

var liquidFormulations = map[string]bool{"EC": true, "SC": true, "SL": true, "EW": true, "ME": true, "OD": true, "SE": true, "CS": true}
var solidFormulations = map[string]bool{"WP": true, "WG": true, "WDG": true, "SP": true, "GR": true, "DP": true, "SG": true}

// SuggestBaseUnit gợi ý đơn vị gốc theo nhóm và dạng thuốc (WF-22, đã chốt 2026-12-14):
// thuốc lỏng → ml, thuốc bột/hạt → g, phân bón rắn → kg, vật tư khác → cái.
func SuggestBaseUnit(categoryCode, formulation string) string {
	f := strings.ToUpper(strings.TrimSpace(formulation))
	switch {
	case liquidFormulations[f]:
		return "ml"
	case solidFormulations[f]:
		return "g"
	}
	switch categoryCode {
	case "PESTICIDE", "GROWTH_REGULATOR":
		return "ml"
	case "FERTILIZER":
		return "kg"
	case "TOOL", "OTHER":
		return "cai"
	}
	return "kg"
}

var ErrUnitNotConvertible = httpx.Validation("Đơn vị không quy đổi được về đơn vị gốc của sản phẩm", map[string]string{"unit_id": "not_convertible"})

// ToBase quy đổi số lượng theo đơn vị bất kỳ về đơn vị gốc của sản phẩm:
// cùng đơn vị → giữ nguyên; có quy đổi riêng của sản phẩm (bao, chai...) → nhân hệ số;
// cùng chiều đo (g↔kg, ml↔l) → theo hệ số chuẩn. Ngược lại từ chối (ADR mục 3).
func ToBase(ctx context.Context, q dbutil.Queryer, farmID, productID, unitID uuid.UUID, qty decimal.Decimal) (decimal.Decimal, error) {
	var baseUnit uuid.UUID
	var baseDim string
	var baseCanon *decimal.Decimal
	err := q.QueryRow(ctx, `SELECT p.base_unit_id, u.dimension, u.to_canonical FROM products p JOIN units u ON u.id = p.base_unit_id
		WHERE p.id=$1 AND p.farm_id=$2 AND p.deleted_at IS NULL`, productID, farmID).Scan(&baseUnit, &baseDim, &baseCanon)
	if errors.Is(err, pgx.ErrNoRows) {
		return decimal.Zero, httpx.Validation("Sản phẩm không tồn tại", map[string]string{"product_id": "not_found"})
	}
	if err != nil {
		return decimal.Zero, err
	}
	if unitID == baseUnit {
		return qty, nil
	}
	var factor decimal.Decimal
	err = q.QueryRow(ctx, `SELECT factor_to_base FROM unit_conversions WHERE product_id=$1 AND unit_id=$2 AND deleted_at IS NULL`,
		productID, unitID).Scan(&factor)
	if err == nil {
		return qty.Mul(factor), nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return decimal.Zero, err
	}
	var dim string
	var canon *decimal.Decimal
	err = q.QueryRow(ctx, `SELECT dimension, to_canonical FROM units WHERE id=$1 AND (farm_id IS NULL OR farm_id=$2) AND deleted_at IS NULL`,
		unitID, farmID).Scan(&dim, &canon)
	if errors.Is(err, pgx.ErrNoRows) {
		return decimal.Zero, ErrUnitNotConvertible
	}
	if err != nil {
		return decimal.Zero, err
	}
	if dim != baseDim || canon == nil || baseCanon == nil || dim == "COUNT" {
		return decimal.Zero, ErrUnitNotConvertible
	}
	return qty.Mul(*canon).Div(*baseCanon), nil
}
