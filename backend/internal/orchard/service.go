package orchard

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Service struct {
	db  *pgxpool.Pool
	now func() time.Time
}

func NewService(db *pgxpool.Pool) *Service { return &Service{db: db, now: time.Now} }

var (
	errIDTaken = httpx.Conflict("ID_TAKEN", "Mã định danh đã được dùng cho bản ghi khác")
	errVersion = httpx.Conflict("VERSION_CONFLICT", "Dữ liệu đã được thay đổi ở nơi khác, vui lòng tải lại")
)

const orchardSelect = `
SELECT o.id, o.farm_id, o.code, o.name, o.planting_area_code, o.area_ha::text, o.planted_on::text,
       o.address, o.latitude::text, o.longitude::text, o.notes, o.status, o.cover_photo_id,
       COALESCE(b.block_count, 0), b.area_ha::text, COALESCE(b.tree_count, 0), COALESCE(b.bearing_count, 0),
       cc.id, o.version, o.created_at, o.updated_at
FROM orchards o
LEFT JOIN LATERAL (
    SELECT count(*) AS block_count, sum(ob.area_ha) AS area_ha,
           sum(COALESCE(tc.tree_count, 0)) AS tree_count, sum(COALESCE(tc.bearing_count, 0)) AS bearing_count
    FROM orchard_blocks ob
    LEFT JOIN LATERAL (
        SELECT tree_count, bearing_count FROM block_tree_counts t
        WHERE t.block_id = ob.id AND t.deleted_at IS NULL
        ORDER BY effective_date DESC, created_at DESC LIMIT 1
    ) tc ON true
    WHERE ob.orchard_id = o.id AND ob.deleted_at IS NULL AND ob.status = 'ACTIVE'
) b ON true
LEFT JOIN LATERAL (
    SELECT id FROM crop_cycles c
    WHERE c.orchard_id = o.id AND c.deleted_at IS NULL AND c.status = 'OPEN' AND c.start_date <= $2::date
    ORDER BY start_date DESC LIMIT 1
) cc ON true
`

func scanOrchard(r pgx.Row) (Orchard, error) {
	var o Orchard
	err := r.Scan(&o.ID, &o.FarmID, &o.Code, &o.Name, &o.PlantingAreaCode, &o.AreaHa, &o.PlantedOn,
		&o.Address, &o.Latitude, &o.Longitude, &o.Notes, &o.Status, &o.CoverPhotoID,
		&o.BlockCount, &o.BlocksAreaHa, &o.TreeCount, &o.BearingCount,
		&o.CurrentCropCycleID, &o.Version, &o.CreatedAt, &o.UpdatedAt)
	if err != nil {
		return o, err
	}
	o.DisplayStatus = displayStatus(o.Status, o.CurrentCropCycleID != nil)
	return o, nil
}

func displayStatus(s Status, hasOpenCycle bool) DisplayStatus {
	switch s {
	case StatusPaused:
		return DisplayPaused
	case StatusArchived:
		return DisplayArchived
	}
	if !hasOpenCycle {
		return DisplayPreparing
	}
	return DisplayActive
}

func (s *Service) today() string { return s.now().In(vnLocation).Format(time.DateOnly) }

var vnLocation = func() *time.Location {
	loc, err := time.LoadLocation("Asia/Ho_Chi_Minh")
	if err != nil {
		return time.FixedZone("ICT", 7*3600)
	}
	return loc
}()

func (s *Service) List(ctx context.Context, farmID uuid.UUID, includeArchived bool) ([]Orchard, error) {
	q := orchardSelect + ` WHERE o.farm_id = $1 AND o.deleted_at IS NULL`
	if !includeArchived {
		q += ` AND o.status <> 'ARCHIVED'`
	}
	q += ` ORDER BY o.name`
	rows, err := s.db.Query(ctx, q, farmID, s.today())
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Orchard, error) { return scanOrchard(r) })
}

func (s *Service) Get(ctx context.Context, farmID, id uuid.UUID) (*Orchard, error) {
	o, err := scanOrchard(s.db.QueryRow(ctx, orchardSelect+` WHERE o.farm_id=$1 AND o.id=$3 AND o.deleted_at IS NULL`,
		farmID, s.today(), id))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &o, nil
}

// OrchardInput dùng cho cả tạo và sửa (WF-04). Số dạng chuỗi để không mất độ chính xác.
type OrchardInput struct {
	ID               *uuid.UUID `json:"id"`
	Code             *string    `json:"code"`
	Name             string     `json:"name"`
	PlantingAreaCode *string    `json:"planting_area_code"`
	AreaHa           *string    `json:"area_ha"`
	PlantedOn        *string    `json:"planted_on"`
	Address          *string    `json:"address"`
	Latitude         *string    `json:"latitude"`
	Longitude        *string    `json:"longitude"`
	Notes            *string    `json:"notes"`
	Status           *Status    `json:"status"`
	Version          int64      `json:"version"`
}

func (in *OrchardInput) validate() error {
	in.Name = strings.TrimSpace(in.Name)
	details := map[string]string{}
	if in.Name == "" {
		details["name"] = "required"
	}
	if in.Status != nil {
		switch *in.Status {
		case StatusActive, StatusPaused, StatusArchived:
		default:
			details["status"] = "invalid"
		}
	}
	if in.PlantedOn != nil && *in.PlantedOn != "" {
		if _, err := time.Parse(time.DateOnly, *in.PlantedOn); err != nil {
			details["planted_on"] = "invalid_date"
		}
	}
	if !validDecimal(in.AreaHa, false) {
		details["area_ha"] = "invalid_number"
	}
	if !validDecimal(in.Latitude, true) {
		details["latitude"] = "invalid_number"
	}
	if !validDecimal(in.Longitude, true) {
		details["longitude"] = "invalid_number"
	}
	if len(details) > 0 {
		return httpx.Validation("Thông tin vườn chưa hợp lệ", details)
	}
	return nil
}

func (s *Service) Create(ctx context.Context, farmID uuid.UUID, in OrchardInput) (*Orchard, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	status := StatusActive
	if in.Status != nil {
		status = *in.Status
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := claimID(ctx, tx, "orchards", farmID, id)
		if err != nil || existed {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO orchards (id, farm_id, code, name, planting_area_code, area_ha, planted_on,
			address, latitude, longitude, notes, status)
			VALUES ($1,$2,$3,$4,$5,$6::numeric,$7::date,$8,$9::numeric,$10::numeric,$11,$12)`,
			id, farmID, nz(in.Code), in.Name, nz(in.PlantingAreaCode), nz(in.AreaHa), nz(in.PlantedOn),
			nz(in.Address), nz(in.Latitude), nz(in.Longitude), nz(in.Notes), status)
		return err
	})
	if err != nil {
		return nil, err
	}
	return s.Get(ctx, farmID, id)
}

// Update áp dụng khóa lạc quan theo version (ADR-016).
func (s *Service) Update(ctx context.Context, farmID, id uuid.UUID, in OrchardInput) (*Orchard, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	status := StatusActive
	if in.Status != nil {
		status = *in.Status
	}
	tag, err := s.db.Exec(ctx, `UPDATE orchards SET code=$4, name=$5, planting_area_code=$6, area_ha=$7::numeric,
		planted_on=$8::date, address=$9, latitude=$10::numeric, longitude=$11::numeric, notes=$12, status=$13
		WHERE farm_id=$1 AND id=$2 AND version=$3 AND deleted_at IS NULL`,
		farmID, id, in.Version, nz(in.Code), in.Name, nz(in.PlantingAreaCode), nz(in.AreaHa), nz(in.PlantedOn),
		nz(in.Address), nz(in.Latitude), nz(in.Longitude), nz(in.Notes), status)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		if _, err := s.Get(ctx, farmID, id); err != nil {
			return nil, err
		}
		return nil, errVersion
	}
	return s.Get(ctx, farmID, id)
}

// Archive lưu trữ vườn thay vì xóa cứng (ADR-016: bản ghi con vẫn hợp lệ).
func (s *Service) Archive(ctx context.Context, farmID, id uuid.UUID) (*Orchard, error) {
	tag, err := s.db.Exec(ctx, `UPDATE orchards SET status='ARCHIVED' WHERE farm_id=$1 AND id=$2 AND deleted_at IS NULL`, farmID, id)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() == 0 {
		return nil, httpx.ErrNotFound
	}
	return s.Get(ctx, farmID, id)
}

// claimID kiểm tra UUID do client sinh (ADR-016). Trả về existed=true nếu bản ghi đã có
// trong cùng trang trại (thao tác tạo được gửi lại sau khi mất phản hồi: trả bản hiện có,
// không ghi đè). UUID đã tồn tại ở trang trại khác bị từ chối.
func claimID(ctx context.Context, tx pgx.Tx, table string, farmID, id uuid.UUID) (existed bool, err error) {
	var owner uuid.UUID
	err = tx.QueryRow(ctx, `SELECT farm_id FROM `+pgx.Identifier{table}.Sanitize()+` WHERE id=$1`, id).Scan(&owner)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if owner != farmID {
		return false, errIDTaken
	}
	return true, nil
}

// ensureInFarm kiểm tra khóa ngoại do client gửi thuộc cùng trang trại (chống IDOR, ADR-016).
func ensureInFarm(ctx context.Context, q interface {
	QueryRow(context.Context, string, ...any) pgx.Row
}, table string, farmID, id uuid.UUID, field string) error {
	var ok bool
	if err := q.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM `+pgx.Identifier{table}.Sanitize()+
		` WHERE id=$1 AND farm_id=$2 AND deleted_at IS NULL)`, id, farmID).Scan(&ok); err != nil {
		return err
	}
	if !ok {
		return httpx.Validation("Tham chiếu không hợp lệ", map[string]string{field: "not_found"})
	}
	return nil
}

func nz(p *string) *string {
	if p == nil || strings.TrimSpace(*p) == "" {
		return nil
	}
	v := strings.TrimSpace(*p)
	return &v
}

func validDecimal(p *string, allowNegative bool) bool {
	v := nz(p)
	if v == nil {
		return true
	}
	str := *v
	if allowNegative {
		str = strings.TrimPrefix(str, "-")
	}
	dot := false
	if str == "" {
		return false
	}
	for _, r := range str {
		switch {
		case r >= '0' && r <= '9':
		case r == '.' && !dot:
			dot = true
		default:
			return false
		}
	}
	return true
}
