package finance

import (
	"context"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

// Phân bổ chi phí chung (ADR-017 quy tắc 4). Khoản chi không gắn vườn được chia cho
// các vườn đang hoạt động theo diện tích (mặc định), số cây hoặc tỷ lệ nhập tay. Kết quả
// lưu thành snapshot trong cost_allocations; báo cáo đọc snapshot nên thêm vườn mới
// không làm đổi số đã phân bổ.

var allocationMethods = map[string]bool{"AREA": true, "TREES": true, "MANUAL": true}

var hundred = decimal.NewFromInt(100)

// ledgerSQL là "sổ chi phí theo vườn": giao dịch có vườn giữ nguyên; khoản chi chung đã
// phân bổ được thay bằng các dòng phân bổ (mỗi vườn một dòng, cùng loại và danh mục).
// Khoản chung chưa phân bổ (chưa có vườn nào) giữ orchard_id rỗng. Tổng toàn trang trại không đổi.
const ledgerSQL = `(
	SELECT f.id, f.farm_id, f.kind, f.category, f.amount_vnd, f.orchard_id, f.crop_cycle_id, f.occurred_on, f.paid_on,
		f.status, f.deleted_at, f.source_type, f.source_id, false AS allocated
	FROM financial_transactions f
	WHERE NOT (f.orchard_id IS NULL AND EXISTS (
		SELECT 1 FROM cost_allocations ca WHERE ca.txn_id = f.id AND ca.deleted_at IS NULL))
	UNION ALL
	SELECT f.id, f.farm_id, f.kind, f.category, ca.amount_vnd, ca.orchard_id, NULL::uuid, f.occurred_on, f.paid_on,
		f.status, f.deleted_at, f.source_type, f.source_id, true
	FROM cost_allocations ca JOIN financial_transactions f ON f.id = ca.txn_id
	WHERE ca.deleted_at IS NULL
)`

// OrchardBasis là một vườn và giá trị dùng để chia.
type OrchardBasis struct {
	OrchardID uuid.UUID       `json:"orchard_id"`
	Name      string          `json:"name"`
	AreaHa    decimal.Decimal `json:"area_ha"`
	Trees     int             `json:"tree_count"`
	Manual    decimal.Decimal `json:"manual_percent"`
	Percent   decimal.Decimal `json:"percent"` // tỷ lệ sẽ áp dụng với cách chia hiện tại (làm tròn để hiển thị)
	weight    decimal.Decimal
}

type AllocationSettings struct {
	Method      string         `json:"method"`
	Basis       string         `json:"basis"` // cách thực sự dùng (EQUAL khi thiếu diện tích/số cây)
	BasisLabel  string         `json:"basis_label"`
	Orchards    []OrchardBasis `json:"orchards"`
	Unallocated int            `json:"unallocated_count"`
}

func basisLabel(b string) string {
	switch b {
	case "AREA":
		return "Theo diện tích"
	case "TREES":
		return "Theo số cây"
	case "MANUAL":
		return "Theo tỷ lệ nhập tay"
	case "EQUAL":
		return "Chia đều (chưa có diện tích hoặc số cây)"
	}
	return b
}

// loadBasis đọc phương pháp và tính tỷ lệ cho các vườn đang hoạt động.
func loadBasis(ctx context.Context, q interface {
	dbutil.Queryer
	Query(context.Context, string, ...any) (pgx.Rows, error)
}, farmID uuid.UUID) (*AllocationSettings, error) {
	st := &AllocationSettings{}
	if err := q.QueryRow(ctx, `SELECT cost_allocation_method FROM farms WHERE id=$1`, farmID).Scan(&st.Method); err != nil {
		return nil, err
	}
	rows, err := q.Query(ctx, `SELECT o.id, o.name, COALESCE(o.area_ha, 0),
		COALESCE((SELECT sum(tc.tree_count) FROM orchard_blocks ob
			CROSS JOIN LATERAL (SELECT tree_count FROM block_tree_counts t WHERE t.block_id=ob.id AND t.deleted_at IS NULL
				ORDER BY effective_date DESC, created_at DESC LIMIT 1) tc
			WHERE ob.orchard_id=o.id AND ob.deleted_at IS NULL), 0)::int,
		COALESCE(s.percent, 0)
		FROM orchards o LEFT JOIN cost_allocation_shares s ON s.farm_id=o.farm_id AND s.orchard_id=o.id
		WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status <> 'ARCHIVED'
		ORDER BY o.created_at, o.name`, farmID)
	if err != nil {
		return nil, err
	}
	st.Orchards, err = pgx.CollectRows(rows, func(r pgx.CollectableRow) (OrchardBasis, error) {
		var b OrchardBasis
		err := r.Scan(&b.OrchardID, &b.Name, &b.AreaHa, &b.Trees, &b.Manual)
		return b, err
	})
	if err != nil {
		return nil, err
	}
	if st.Orchards == nil {
		st.Orchards = []OrchardBasis{}
	}
	st.Basis = st.Method
	weights := make([]decimal.Decimal, len(st.Orchards))
	total := decimal.Zero
	fill := func(basis string) {
		total = decimal.Zero
		for i, o := range st.Orchards {
			switch basis {
			case "AREA":
				weights[i] = o.AreaHa
			case "TREES":
				weights[i] = decimal.NewFromInt(int64(o.Trees))
			case "MANUAL":
				weights[i] = o.Manual
			default:
				weights[i] = decimal.NewFromInt(1)
			}
			total = total.Add(weights[i])
		}
		st.Basis = basis
	}
	fill(st.Method)
	// Thiếu dữ liệu: diện tích → số cây → chia đều. Tỷ lệ tay đã được kiểm tra khi lưu.
	if !total.IsPositive() && st.Method == "AREA" {
		fill("TREES")
	}
	if !total.IsPositive() {
		fill("EQUAL")
	}
	for i := range st.Orchards {
		st.Orchards[i].weight = weights[i]
		if total.IsPositive() {
			st.Orchards[i].Percent = weights[i].Mul(hundred).Div(total).Round(4)
		}
	}
	st.BasisLabel = basisLabel(st.Basis)
	return st, nil
}

// split chia số tiền theo trọng số (diện tích, số cây hoặc tỷ lệ), làm tròn từng phần về VND;
// phần lẻ dồn vào vườn cuối có trọng số dương để tổng luôn bằng số gốc (ADR-017 quy tắc 8).
func split(amount decimal.Decimal, weights []decimal.Decimal) []decimal.Decimal {
	out := make([]decimal.Decimal, len(weights))
	total := decimal.Zero
	last := -1
	for i, w := range weights {
		if w.IsPositive() {
			total = total.Add(w)
			last = i
		}
	}
	rest := amount
	for i, w := range weights {
		if i == last {
			out[i] = rest
			break
		}
		if w.IsPositive() {
			out[i] = dbutil.RoundVND(amount.Mul(w).Div(total))
			rest = rest.Sub(out[i])
		}
	}
	return out
}

// AllocatePending phân bổ các khoản chi chung đã xác nhận nhưng chưa có snapshot.
// Gọi trước mỗi báo cáo; chạy trong transaction có khóa theo trang trại nên an toàn khi gọi đồng thời.
func (s *Service) AllocatePending(ctx context.Context, farmID uuid.UUID) error {
	var pending bool
	if err := s.db.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM financial_transactions f
		WHERE f.farm_id=$1 AND f.orchard_id IS NULL AND f.kind='EXPENSE' AND f.status='CONFIRMED' AND f.deleted_at IS NULL
		AND NOT EXISTS (SELECT 1 FROM cost_allocations ca WHERE ca.txn_id=f.id AND ca.deleted_at IS NULL))`, farmID).Scan(&pending); err != nil {
		return err
	}
	if !pending {
		return nil
	}
	return database.WithTx(ctx, s.db, func(tx pgx.Tx) error { return allocatePendingTx(ctx, tx, farmID) })
}

func allocatePendingTx(ctx context.Context, tx pgx.Tx, farmID uuid.UUID) error {
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('cost_alloc:' || $1::text, 0))`, farmID); err != nil {
		return err
	}
	st, err := loadBasis(ctx, tx, farmID)
	if err != nil {
		return err
	}
	if len(st.Orchards) == 0 {
		return nil // chưa có vườn: để nguyên là "chi phí chung chưa phân bổ"
	}
	percents := make([]decimal.Decimal, len(st.Orchards))
	weights := make([]decimal.Decimal, len(st.Orchards))
	for i, o := range st.Orchards {
		percents[i] = o.Percent
		weights[i] = o.weight
	}
	rows, err := tx.Query(ctx, `SELECT f.id, f.amount_vnd FROM financial_transactions f
		WHERE f.farm_id=$1 AND f.orchard_id IS NULL AND f.kind='EXPENSE' AND f.status='CONFIRMED' AND f.deleted_at IS NULL
		AND NOT EXISTS (SELECT 1 FROM cost_allocations ca WHERE ca.txn_id=f.id AND ca.deleted_at IS NULL)`, farmID)
	if err != nil {
		return err
	}
	type txn struct {
		id     uuid.UUID
		amount decimal.Decimal
	}
	txns, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (txn, error) {
		var t txn
		err := r.Scan(&t.id, &t.amount)
		return t, err
	})
	if err != nil {
		return err
	}
	batch := &pgx.Batch{}
	for _, t := range txns {
		parts := split(t.amount, weights)
		for i, o := range st.Orchards {
			if !weights[i].IsPositive() {
				continue
			}
			batch.Queue(`INSERT INTO cost_allocations (id, farm_id, txn_id, orchard_id, amount_vnd, percent, basis)
				VALUES ($1,$2,$3,$4,$5,$6,$7) ON CONFLICT DO NOTHING`, uuid.New(), farmID, t.id, o.OrchardID, parts[i], percents[i], st.Basis)
		}
	}
	return tx.SendBatch(ctx, batch).Close()
}

func (s *Service) AllocationSettings(ctx context.Context, farmID uuid.UUID) (*AllocationSettings, error) {
	st, err := loadBasis(ctx, s.db, farmID)
	if err != nil {
		return nil, err
	}
	err = s.db.QueryRow(ctx, `SELECT count(*) FROM financial_transactions f
		WHERE f.farm_id=$1 AND f.orchard_id IS NULL AND f.kind='EXPENSE' AND f.status='CONFIRMED' AND f.deleted_at IS NULL
		AND NOT EXISTS (SELECT 1 FROM cost_allocations ca WHERE ca.txn_id=f.id AND ca.deleted_at IS NULL)`, farmID).Scan(&st.Unallocated)
	return st, err
}

type AllocationShare struct {
	OrchardID uuid.UUID `json:"orchard_id"`
	Percent   string    `json:"percent"`
}

type AllocationInput struct {
	Method string            `json:"method"`
	Shares []AllocationShare `json:"shares"`
	// ApplyFrom: tính lại các khoản chi chung từ ngày này. Rỗng = chỉ áp dụng cho khoản mới.
	ApplyFrom *string `json:"apply_from"`
}

// UpdateAllocation đổi cách phân bổ. Các khoản đã phân bổ trước ApplyFrom giữ nguyên snapshot.
func (s *Service) UpdateAllocation(ctx context.Context, farmID, userID uuid.UUID, in AllocationInput) (*AllocationSettings, error) {
	if !allocationMethods[in.Method] {
		return nil, httpx.Validation("Cách phân bổ không hợp lệ", map[string]string{"method": "invalid"})
	}
	if in.ApplyFrom != nil && !dbutil.ValidDate(*in.ApplyFrom) {
		return nil, httpx.Validation("Ngày áp dụng không hợp lệ", map[string]string{"apply_from": "invalid_date"})
	}
	shares := map[uuid.UUID]decimal.Decimal{}
	if in.Method == "MANUAL" {
		total := decimal.Zero
		for _, sh := range in.Shares {
			p, err := decimal.NewFromString(sh.Percent)
			if err != nil || p.IsNegative() || p.GreaterThan(hundred) {
				return nil, httpx.Validation("Tỷ lệ không hợp lệ", map[string]string{"shares": "invalid_percent"})
			}
			shares[sh.OrchardID] = p
			total = total.Add(p)
		}
		if !total.Equal(hundred) {
			return nil, httpx.Validation("Tổng tỷ lệ các vườn phải bằng 100%", map[string]string{"shares": "sum_not_100"})
		}
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('cost_alloc:' || $1::text, 0))`, farmID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE farms SET cost_allocation_method=$2 WHERE id=$1`, farmID, in.Method); err != nil {
			return err
		}
		if in.Method == "MANUAL" {
			if _, err := tx.Exec(ctx, `DELETE FROM cost_allocation_shares WHERE farm_id=$1`, farmID); err != nil {
				return err
			}
			for id, p := range shares {
				if err := dbutil.EnsureInFarm(ctx, tx, "orchards", farmID, id, "shares"); err != nil {
					return err
				}
				if _, err := tx.Exec(ctx, `INSERT INTO cost_allocation_shares (farm_id, orchard_id, percent) VALUES ($1,$2,$3)`,
					farmID, id, p); err != nil {
					return err
				}
			}
		}
		if in.ApplyFrom != nil {
			if _, err := tx.Exec(ctx, `UPDATE cost_allocations ca SET deleted_at=now()
				FROM financial_transactions f WHERE f.id=ca.txn_id AND ca.farm_id=$1 AND ca.deleted_at IS NULL
				AND f.occurred_on >= $2::date`, farmID, *in.ApplyFrom); err != nil {
				return err
			}
		}
		if _, err := tx.Exec(ctx, `INSERT INTO audit_logs (farm_id, user_id, action, entity_type, entity_id, payload)
			VALUES ($1,$2,'UPDATE','cost_allocation',$1, jsonb_build_object('method',$3::text,'apply_from',$4::text))`,
			farmID, userID, in.Method, in.ApplyFrom); err != nil {
			return err
		}
		return allocatePendingTx(ctx, tx, farmID)
	})
	if err != nil {
		return nil, err
	}
	return s.AllocationSettings(ctx, farmID)
}

// allocatedFor trả phần chi phí chung đã phân bổ cho vườn trong kỳ và cơ sở phân bổ của một vườn trong kỳ, để ghi rõ trên báo cáo.
func (s *Service) allocatedFor(ctx context.Context, farmID, orchardID uuid.UUID, sc *Scope) (decimal.Decimal, []string, error) {
	var amt decimal.Decimal
	var bases []string
	err := s.db.QueryRow(ctx, `SELECT COALESCE(sum(ca.amount_vnd),0), COALESCE(array_agg(DISTINCT ca.basis) FILTER (WHERE ca.basis IS NOT NULL), '{}')
		FROM cost_allocations ca JOIN financial_transactions f ON f.id=ca.txn_id
		WHERE ca.farm_id=$1 AND ca.orchard_id=$2 AND ca.deleted_at IS NULL AND f.status='CONFIRMED' AND f.deleted_at IS NULL
		AND f.occurred_on BETWEEN $3::date AND $4::date`, farmID, orchardID, sc.From, sc.To).Scan(&amt, &bases)
	return amt, bases, err
}
