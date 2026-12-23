// Package assistant là trợ lý rà soát dữ liệu (Phase 5).
// Phần kiểm tra dữ liệu chạy bằng luật cố định trên server và luôn dùng được. AI (Claude) chỉ giải thích
// và trả lời câu hỏi dựa trên số liệu tổng hợp server gửi kèm; AI không đọc thẳng CSDL và không ghi gì.
package assistant

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
)

// Ngưỡng kiểm tra [GIẢ ĐỊNH], ghi trong ADR mục Phase 5.
const (
	staleDraftDays    = 7   // bản nháp quá 7 ngày chưa xác nhận
	longCycleDays     = 450 // mùa vụ mở quá ~15 tháng
	soldOverHarvestPc = 5   // bán theo cân nhiều hơn thu hoạch quá 5%
)

// Finding là một điểm dữ liệu nên xem lại. Count là số bản ghi liên quan; Items là vài ví dụ cụ thể.
type Finding struct {
	Code     string   `json:"code"`
	Severity string   `json:"severity"` // HIGH | MEDIUM | LOW
	Title    string   `json:"title"`
	Detail   string   `json:"detail"`
	Action   string   `json:"action"` // nên làm gì
	Count    int      `json:"count"`
	Items    []string `json:"items"`
}

type check struct {
	code, severity, title, action string
	// query trả các dòng (nhãn) cho trang trại $1, ngày hôm nay $2, vườn $3 (có thể null).
	query  string
	detail func(n int) string
}

var checks = []check{
	{
		code: "STALE_DRAFTS", severity: "HIGH", title: "Bản nháp lâu chưa xác nhận",
		action: "Chạm vào bản nháp trong Nhật ký, Thu chi hoặc Phiếu nhập kho (Cài đặt) để sửa, xác nhận hoặc hủy; bản nháp không được tính vào báo cáo.",
		detail: func(n int) string {
			return fmt.Sprintf("%d bản ghi ở trạng thái nháp quá %d ngày. Báo cáo chi phí, sản lượng chỉ tính bản ghi đã xác nhận nên đang thiếu số liệu.", n, staleDraftDays)
		},
		query: `SELECT label FROM (
			SELECT a.performed_on AS d, 'Nhật ký ' || lower(at.name) || ' ngày ' || to_char(a.performed_on, 'DD/MM/YYYY') AS label
			FROM farm_activities a JOIN activity_types at ON at.id=a.activity_type_id
			WHERE a.farm_id=$1 AND a.status='DRAFT' AND a.deleted_at IS NULL AND a.performed_on < $2::date - ` + itoa(staleDraftDays) + `
				AND ($3::uuid IS NULL OR EXISTS (SELECT 1 FROM activity_targets t WHERE t.activity_id=a.id AND t.orchard_id=$3 AND t.deleted_at IS NULL))
			UNION ALL
			SELECT f.occurred_on, 'Khoản thu/chi ngày ' || to_char(f.occurred_on, 'DD/MM/YYYY') FROM financial_transactions f
			WHERE f.farm_id=$1 AND f.status='DRAFT' AND f.source_type='manual' AND f.deleted_at IS NULL
				AND f.occurred_on < $2::date - ` + itoa(staleDraftDays) + ` AND ($3::uuid IS NULL OR f.orchard_id=$3)
			UNION ALL
			SELECT h.harvested_on, 'Thu hoạch ngày ' || to_char(h.harvested_on, 'DD/MM/YYYY') FROM harvests h
			WHERE h.farm_id=$1 AND h.status='DRAFT' AND h.deleted_at IS NULL AND h.harvested_on < $2::date - ` + itoa(staleDraftDays) + `
				AND ($3::uuid IS NULL OR h.orchard_id=$3)
			UNION ALL
			SELECT s.sold_on, 'Phiếu bán ngày ' || to_char(s.sold_on, 'DD/MM/YYYY') FROM sales s
			WHERE s.farm_id=$1 AND s.status='DRAFT' AND s.deleted_at IS NULL AND s.sold_on < $2::date - ` + itoa(staleDraftDays) + `
				AND ($3::uuid IS NULL OR s.orchard_id=$3)
			UNION ALL
			SELECT p.purchased_on, 'Phiếu nhập kho ngày ' || to_char(p.purchased_on, 'DD/MM/YYYY') FROM purchases p
			WHERE p.farm_id=$1 AND p.status='DRAFT' AND p.deleted_at IS NULL AND p.purchased_on < $2::date - ` + itoa(staleDraftDays) + `
				AND $3::uuid IS NULL
		) x ORDER BY d`,
	},
	{
		code: "NEGATIVE_STOCK", severity: "HIGH", title: "Tồn kho âm",
		action: "Ghi phiếu nhập kho còn thiếu hoặc kiểm kê lại; giá vốn của lần xuất đang tạm tính.",
		detail: func(n int) string {
			return fmt.Sprintf("%d vật tư có số tồn âm: đã ghi xuất dùng nhiều hơn số đã nhập.", n)
		},
		// Số kiểu Việt Nam (-8.500 g): to_char ra "-8,500." rồi đổi dấu.
		query: `SELECT p.name || ': ' || translate(rtrim(to_char(round(sum(it.base_quantity), 3), 'FM999G999G999G990D999'), '.'), ',.', '.,')
				|| ' ' || u.code
			FROM inventory_transactions it JOIN products p ON p.id=it.product_id JOIN units u ON u.id=p.base_unit_id
			WHERE it.farm_id=$1 AND it.deleted_at IS NULL AND $2::date IS NOT NULL AND $3::uuid IS NULL
			GROUP BY p.id, p.name, u.code HAVING sum(it.base_quantity) < 0 ORDER BY p.name`,
	},
	{
		code: "SOLD_MORE_THAN_HARVESTED", severity: "MEDIUM", title: "Bán nhiều hơn thu hoạch",
		action: "Kiểm tra phiếu thu hoạch còn thiếu hoặc khối lượng trên phiếu bán.",
		detail: func(n int) string {
			return fmt.Sprintf("%d vườn có khối lượng bán theo cân trong 12 tháng qua lớn hơn sản lượng thu hoạch đã ghi quá %d%%.", n, soldOverHarvestPc)
		},
		query: `SELECT o.name || ': bán ' || round(sold.kg)::text || ' kg, thu hoạch ' || round(COALESCE(hv.kg, 0))::text || ' kg'
			FROM orchards o
			JOIN LATERAL (SELECT sum(si.weight_kg) AS kg FROM sales s JOIN sale_items si ON si.sale_id=s.id AND si.deleted_at IS NULL
				WHERE s.orchard_id=o.id AND s.status='CONFIRMED' AND s.deleted_at IS NULL AND s.sale_type='BY_WEIGHT'
					AND s.sold_on > $2::date - 365) sold ON sold.kg > 0
			LEFT JOIN LATERAL (SELECT sum(hi.weight_kg) AS kg FROM harvests h JOIN harvest_items hi ON hi.harvest_id=h.id AND hi.deleted_at IS NULL
				WHERE h.orchard_id=o.id AND h.status='CONFIRMED' AND h.deleted_at IS NULL AND h.harvested_on > $2::date - 380) hv ON true
			WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND ($3::uuid IS NULL OR o.id=$3)
				AND sold.kg > COALESCE(hv.kg, 0) * (1 + ` + itoa(soldOverHarvestPc) + `/100.0)
			ORDER BY o.name`,
	},
	{
		code: "NO_OPEN_CYCLE", severity: "MEDIUM", title: "Vườn chưa có mùa vụ đang mở",
		action: "Tạo mùa vụ cho vườn để chi phí và sản lượng được gom đúng vụ.",
		detail: func(n int) string {
			return fmt.Sprintf("%d vườn đang hoạt động nhưng không có mùa vụ đang mở; chi phí ghi vào sẽ không gắn với vụ nào.", n)
		},
		query: `SELECT o.name FROM orchards o WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status='ACTIVE'
			AND ($3::uuid IS NULL OR o.id=$3) AND $2::date IS NOT NULL
			AND NOT EXISTS (SELECT 1 FROM crop_cycles c WHERE c.orchard_id=o.id AND c.status='OPEN' AND c.deleted_at IS NULL)
			ORDER BY o.name`,
	},
	{
		code: "LONG_OPEN_CYCLE", severity: "LOW", title: "Mùa vụ mở quá lâu",
		action: "Kết thúc mùa vụ cũ khi đã thu hoạch xong để so sánh giữa các vụ chính xác.",
		detail: func(n int) string {
			return fmt.Sprintf("%d mùa vụ đã mở hơn %d ngày.", n, longCycleDays)
		},
		query: `SELECT o.name || ' · ' || c.name || ' (từ ' || to_char(c.start_date, 'DD/MM/YYYY') || ')'
			FROM crop_cycles c JOIN orchards o ON o.id=c.orchard_id AND o.deleted_at IS NULL
			WHERE c.farm_id=$1 AND c.status='OPEN' AND c.deleted_at IS NULL AND c.start_date < $2::date - ` + itoa(longCycleDays) + `
				AND ($3::uuid IS NULL OR c.orchard_id=$3)
			ORDER BY c.start_date`,
	},
	{
		code: "MISSING_TREE_COUNT", severity: "LOW", title: "Thiếu số cây cho trái",
		action: "Ghi số cây cho trái ở màn Sửa vườn để tính được năng suất kg/cây.",
		detail: func(n int) string {
			return fmt.Sprintf("%d vườn chưa ghi số cây cho trái nên chưa tính được kg/cây.", n)
		},
		query: `SELECT o.name FROM orchards o WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status <> 'ARCHIVED'
			AND ($3::uuid IS NULL OR o.id=$3) AND $2::date IS NOT NULL
			AND COALESCE((SELECT sum(tc.bearing_count) FROM orchard_blocks ob
				LEFT JOIN LATERAL (SELECT bearing_count FROM block_tree_counts t WHERE t.block_id=ob.id AND t.deleted_at IS NULL
					ORDER BY effective_date DESC, created_at DESC LIMIT 1) tc ON true
				WHERE ob.orchard_id=o.id AND ob.deleted_at IS NULL AND ob.status='ACTIVE'), 0) = 0
			ORDER BY o.name`,
	},
	{
		code: "MISSING_AREA", severity: "LOW", title: "Thiếu diện tích vườn",
		action: "Nhập diện tích vườn để tính lãi/ha, chi phí/ha và phân bổ chi phí chung theo diện tích.",
		detail: func(n int) string { return fmt.Sprintf("%d vườn chưa có diện tích.", n) },
		query: `SELECT o.name FROM orchards o WHERE o.farm_id=$1 AND o.deleted_at IS NULL AND o.status <> 'ARCHIVED'
			AND ($3::uuid IS NULL OR o.id=$3) AND $2::date IS NOT NULL AND (o.area_ha IS NULL OR o.area_ha <= 0)
			ORDER BY o.name`,
	},
}

const maxItems = 5

func itoa(n int) string { return fmt.Sprint(n) }

// Checks chạy mọi luật kiểm tra; chỉ trả các luật có phát hiện.
func Checks(ctx context.Context, db *pgxpool.Pool, farmID uuid.UUID, orchardID *uuid.UUID, now time.Time) ([]Finding, error) {
	today := now.In(dbutil.VNLocation).Format(time.DateOnly)
	out := []Finding{}
	for _, c := range checks {
		rows, err := db.Query(ctx, c.query, farmID, today, orchardID)
		if err != nil {
			return nil, fmt.Errorf("check %s: %w", c.code, err)
		}
		labels, err := pgx.CollectRows(rows, pgx.RowTo[string])
		if err != nil {
			return nil, fmt.Errorf("check %s: %w", c.code, err)
		}
		if len(labels) == 0 {
			continue
		}
		items := labels
		if len(items) > maxItems {
			items = items[:maxItems]
		}
		out = append(out, Finding{Code: c.code, Severity: c.severity, Title: c.title, Detail: c.detail(len(labels)),
			Action: c.action, Count: len(labels), Items: items})
	}
	return out, nil
}
