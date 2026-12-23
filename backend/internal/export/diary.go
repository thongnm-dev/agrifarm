package export

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/dbutil"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Service struct{ db *pgxpool.Pool }

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db} }

type DiaryInput struct {
	OrchardID uuid.UUID
	CycleID   *uuid.UUID
	From, To  string // dùng khi không chọn mùa vụ
}

// Diary dựng nhật ký canh tác của một vườn (ADR mục 4, truy xuất nguồn gốc): ngày, khu vực,
// loại hoạt động, sản phẩm, hoạt chất, liều lượng, số lượng, thời gian cách ly, người thực
// hiện và các lần thu hoạch. Chỉ gồm bản ghi đã xác nhận.
func (s *Service) Diary(ctx context.Context, farmID uuid.UUID, in DiaryInput) (*Document, string, error) {
	var farmName, orchName string
	var orchCode, areaCode *string
	var area *decimal.Decimal
	err := s.db.QueryRow(ctx, `SELECT f.name, o.name, o.code, o.planting_area_code, o.area_ha FROM orchards o JOIN farms f ON f.id=o.farm_id
		WHERE o.id=$1 AND o.farm_id=$2 AND o.deleted_at IS NULL`, in.OrchardID, farmID).Scan(&farmName, &orchName, &orchCode, &areaCode, &area)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, "", httpx.Validation("Vườn không tồn tại", map[string]string{"orchard_id": "not_found"})
	}
	if err != nil {
		return nil, "", err
	}
	period := ""
	from, to := in.From, in.To
	if in.CycleID != nil {
		var name, start string
		var end *string
		err := s.db.QueryRow(ctx, `SELECT name, start_date::text, end_date::text FROM crop_cycles
			WHERE id=$1 AND orchard_id=$2 AND farm_id=$3 AND deleted_at IS NULL`, *in.CycleID, in.OrchardID, farmID).Scan(&name, &start, &end)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, "", httpx.Validation("Mùa vụ không thuộc vườn này", map[string]string{"crop_cycle_id": "not_found"})
		}
		if err != nil {
			return nil, "", err
		}
		from, to = start, dbutil.Today(time.Now())
		if end != nil {
			to = *end
		}
		period = name + " (" + fmtDate(from) + " – " + fmtDate(to) + ")"
	} else {
		if !dbutil.ValidDate(from) || !dbutil.ValidDate(to) || from > to {
			return nil, "", httpx.Validation("Chọn mùa vụ hoặc khoảng ngày hợp lệ", map[string]string{"from": "invalid_date", "to": "invalid_date"})
		}
		period = fmtDate(from) + " – " + fmtDate(to)
	}

	acts, err := s.activities(ctx, farmID, in, from, to)
	if err != nil {
		return nil, "", err
	}
	harvests, err := s.harvests(ctx, farmID, in, from, to)
	if err != nil {
		return nil, "", err
	}

	meta := [][2]string{{"Trang trại", farmName}, {"Vườn", orchName}}
	if orchCode != nil && *orchCode != "" {
		meta = append(meta, [2]string{"Mã vườn", *orchCode})
	}
	code := "Chưa khai báo"
	if areaCode != nil && *areaCode != "" {
		code = *areaCode
	}
	meta = append(meta, [2]string{"Mã số vùng trồng", code})
	if area != nil {
		meta = append(meta, [2]string{"Diện tích", fmtNum(*area, 4) + " ha"})
	}
	meta = append(meta, [2]string{"Kỳ", period}, [2]string{"Ngày xuất", fmtDate(dbutil.Today(time.Now()))})

	doc := &Document{
		Title: "Nhật ký canh tác – " + orchName,
		Meta:  meta,
		Sections: []Table{
			{
				Title:   "Hoạt động chăm sóc",
				Headers: []string{"Ngày", "Khu vực", "Công việc", "Sản phẩm", "Hoạt chất", "Liều lượng", "Số lượng", "Cách ly (ngày)", "Người thực hiện", "Ghi chú"},
				Widths:  []float64{5, 6, 6, 8, 7, 7, 5, 4, 6, 8},
				Rows:    acts,
				Numeric: map[int]bool{7: true},
			},
			{
				Title:   "Thu hoạch",
				Headers: []string{"Ngày", "Khu vực", "Phân loại", "Sản lượng (kg)", "Ghi chú"},
				Widths:  []float64{5, 7, 14, 5, 10},
				Rows:    harvests,
				Numeric: map[int]bool{3: true},
			},
		},
		Notes: []string{
			"Chỉ gồm bản ghi đã xác nhận. Số lượng vật tư là phần dùng cho vườn này khi một lần làm áp dụng cho nhiều vườn.",
			"Thời gian cách ly lấy theo thông tin sản phẩm đã khai báo, không phải khuyến cáo kỹ thuật.",
		},
	}
	// Vườn không chia khu thì cột "Khu vực" dòng nào cũng là "Cả vườn": bỏ đi cho gọn.
	var blocks int
	if err := s.db.QueryRow(ctx, `SELECT count(*) FROM orchard_blocks WHERE orchard_id=$1 AND farm_id=$2 AND deleted_at IS NULL`,
		in.OrchardID, farmID).Scan(&blocks); err != nil {
		return nil, "", err
	}
	if blocks < 2 {
		for i := range doc.Sections {
			doc.Sections[i].dropColumn(1)
		}
	}
	file := "nhat-ky-" + slug(orchName) + "-" + strings.ReplaceAll(from, "-", "") + "-" + strings.ReplaceAll(to, "-", "")
	return doc, file, nil
}

func (s *Service) activities(ctx context.Context, farmID uuid.UUID, in DiaryInput, from, to string) ([][]string, error) {
	rows, err := s.db.Query(ctx, `SELECT a.id, a.performed_on::text, aty.name,
		COALESCE(NULLIF(a.performed_by, ''), u.full_name, ''), COALESCE(a.notes, ''),
		COALESCE(string_agg(DISTINCT ob.name, ', ') FILTER (WHERE t.block_id IS NOT NULL), ''),
		bool_or(t.block_id IS NULL), sum(t.share)
		FROM farm_activities a
		JOIN activity_types aty ON aty.id=a.activity_type_id
		JOIN activity_targets t ON t.activity_id=a.id AND t.deleted_at IS NULL AND t.orchard_id=$2
		LEFT JOIN orchard_blocks ob ON ob.id=t.block_id
		LEFT JOIN users u ON u.id=a.created_by
		WHERE a.farm_id=$1 AND a.status='CONFIRMED' AND a.deleted_at IS NULL
			AND a.performed_on BETWEEN $3::date AND $4::date AND ($5::uuid IS NULL OR t.crop_cycle_id=$5)
		GROUP BY a.id, a.performed_on, aty.name, a.performed_by, u.full_name, a.notes
		ORDER BY a.performed_on, a.created_at`, farmID, in.OrchardID, from, to, in.CycleID)
	if err != nil {
		return nil, err
	}
	type act struct {
		id                          uuid.UUID
		on, typ, who, notes, blocks string
		wholeOrchard                bool
		share                       decimal.Decimal
	}
	acts, err := pgx.CollectRows(rows, func(r pgx.CollectableRow) (act, error) {
		var a act
		err := r.Scan(&a.id, &a.on, &a.typ, &a.who, &a.notes, &a.blocks, &a.wholeOrchard, &a.share)
		return a, err
	})
	if err != nil {
		return nil, err
	}
	ids := make([]uuid.UUID, len(acts))
	for i, a := range acts {
		ids[i] = a.id
	}
	type line struct {
		product, ingredient, dosage, unit string
		qty                               decimal.Decimal
		water                             *decimal.Decimal
		phi                               *int
	}
	lines := map[uuid.UUID][]line{}
	if len(ids) > 0 {
		prow, err := s.db.Query(ctx, `SELECT ap.activity_id, p.name, COALESCE(pi.active_ingredient, ''), COALESCE(ap.dosage_note, ''),
			un.name, ap.quantity, ap.water_liters, pi.phi_days
			FROM activity_products ap JOIN products p ON p.id=ap.product_id JOIN units un ON un.id=ap.unit_id
			LEFT JOIN pesticide_infos pi ON pi.product_id=p.id AND pi.deleted_at IS NULL
			WHERE ap.activity_id = ANY($1) AND ap.deleted_at IS NULL ORDER BY ap.activity_id, ap.position`, ids)
		if err != nil {
			return nil, err
		}
		for prow.Next() {
			var id uuid.UUID
			var l line
			if err := prow.Scan(&id, &l.product, &l.ingredient, &l.dosage, &l.unit, &l.qty, &l.water, &l.phi); err != nil {
				prow.Close()
				return nil, err
			}
			lines[id] = append(lines[id], l)
		}
		prow.Close()
		if err := prow.Err(); err != nil {
			return nil, err
		}
	}
	out := [][]string{}
	for _, a := range acts {
		where := a.blocks
		if a.wholeOrchard {
			where = "Cả vườn"
			if a.blocks != "" {
				where += ", " + a.blocks
			}
		}
		share := a.share
		if share.GreaterThan(decimal.NewFromInt(1)) {
			share = decimal.NewFromInt(1)
		}
		ls := lines[a.id]
		if len(ls) == 0 {
			out = append(out, []string{fmtDate(a.on), where, a.typ, "", "", "", "", "", a.who, a.notes})
			continue
		}
		for i, l := range ls {
			dosage := l.dosage
			if l.water != nil && l.water.IsPositive() {
				w := "pha " + fmtNum(l.water.Mul(share), 1) + " lít nước"
				dosage = strings.TrimSpace(strings.Trim(dosage+"; "+w, "; "))
			}
			phi := ""
			if l.phi != nil {
				phi = itoa(*l.phi)
			}
			notes := ""
			if i == 0 {
				notes = a.notes
			}
			out = append(out, []string{fmtDate(a.on), where, a.typ, l.product, l.ingredient, dosage,
				fmtNum(l.qty.Mul(share), 3) + " " + l.unit, phi, a.who, notes})
		}
	}
	return out, nil
}

func (s *Service) harvests(ctx context.Context, farmID uuid.UUID, in DiaryInput, from, to string) ([][]string, error) {
	rows, err := s.db.Query(ctx, `SELECT h.harvested_on::text, COALESCE(ob.name, 'Cả vườn'),
		string_agg(g.name || ': ' || hi.weight_kg::text, '; ' ORDER BY g.sort_order), sum(hi.weight_kg), COALESCE(h.notes, '')
		FROM harvests h JOIN harvest_items hi ON hi.harvest_id=h.id AND hi.deleted_at IS NULL
		JOIN harvest_grades g ON g.id=hi.grade_id
		LEFT JOIN orchard_blocks ob ON ob.id=h.block_id
		WHERE h.farm_id=$1 AND h.orchard_id=$2 AND h.status='CONFIRMED' AND h.deleted_at IS NULL
			AND h.harvested_on BETWEEN $3::date AND $4::date AND ($5::uuid IS NULL OR h.crop_cycle_id=$5)
		GROUP BY h.id, h.harvested_on, ob.name, h.notes ORDER BY h.harvested_on, h.created_at`,
		farmID, in.OrchardID, from, to, in.CycleID)
	if err != nil {
		return nil, err
	}
	out := [][]string{}
	total := decimal.Zero
	for rows.Next() {
		var on, block, grades, notes string
		var kg decimal.Decimal
		if err := rows.Scan(&on, &block, &grades, &kg, &notes); err != nil {
			rows.Close()
			return nil, err
		}
		total = total.Add(kg)
		out = append(out, []string{fmtDate(on), block, prettyGrades(grades), fmtNum(kg, 3), notes})
	}
	rows.Close()
	if len(out) > 0 {
		out = append(out, []string{"", "", "Tổng", fmtNum(total, 3), ""})
	}
	return out, rows.Err()
}

// prettyGrades: "Loại 1: 800.000" → "Loại 1: 800 kg".
func prettyGrades(s string) string {
	parts := strings.Split(s, "; ")
	for i, p := range parts {
		name, v, ok := strings.Cut(p, ": ")
		if !ok {
			continue
		}
		if d, err := decimal.NewFromString(v); err == nil {
			parts[i] = name + ": " + fmtNum(d, 3) + " kg"
		}
	}
	return strings.Join(parts, "; ")
}

// slug: tên file ASCII, không dấu.
func slug(s string) string {
	var b strings.Builder
	for _, r := range strings.ToLower(removeAccents(s)) {
		switch {
		case r >= 'a' && r <= 'z', r >= '0' && r <= '9':
			b.WriteRune(r)
		case b.Len() > 0 && !strings.HasSuffix(b.String(), "-"):
			b.WriteByte('-')
		}
	}
	return strings.Trim(b.String(), "-")
}

var accents = map[rune]rune{}

func init() {
	groups := map[rune]string{
		'a': "àáạảãâầấậẩẫăằắặẳẵ", 'e': "èéẹẻẽêềếệểễ", 'i': "ìíịỉĩ", 'o': "òóọỏõôồốộổỗơờớợởỡ",
		'u': "ùúụủũưừứựửữ", 'y': "ỳýỵỷỹ", 'd': "đ",
		'A': "ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ", 'E': "ÈÉẸẺẼÊỀẾỆỂỄ", 'I': "ÌÍỊỈĨ", 'O': "ÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ",
		'U': "ÙÚỤỦŨƯỪỨỰỬỮ", 'Y': "ỲÝỴỶỸ", 'D': "Đ",
	}
	for base, chars := range groups {
		for _, c := range chars {
			accents[c] = base
		}
	}
}

func removeAccents(s string) string {
	return strings.Map(func(r rune) rune {
		if b, ok := accents[r]; ok {
			return b
		}
		return r
	}, s)
}
