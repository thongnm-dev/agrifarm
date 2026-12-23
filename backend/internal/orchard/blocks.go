package orchard

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"github.com/thongnm-dev/agrifarm/backend/internal/platform/database"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

const blockSelect = `
SELECT ob.id, ob.farm_id, ob.orchard_id, ob.name, ob.variety_id, v.name, ob.area_ha::text, ob.planted_year,
       ob.planting_area_code, ob.status, COALESCE(tc.tree_count, 0), COALESCE(tc.bearing_count, 0),
       ob.version, ob.created_at, ob.updated_at
FROM orchard_blocks ob
LEFT JOIN varieties v ON v.id = ob.variety_id
LEFT JOIN LATERAL (
    SELECT tree_count, bearing_count FROM block_tree_counts t
    WHERE t.block_id = ob.id AND t.deleted_at IS NULL
    ORDER BY effective_date DESC, created_at DESC LIMIT 1
) tc ON true
`

func scanBlock(r pgx.Row) (Block, error) {
	var b Block
	err := r.Scan(&b.ID, &b.FarmID, &b.OrchardID, &b.Name, &b.VarietyID, &b.VarietyName, &b.AreaHa, &b.PlantedYear,
		&b.PlantingAreaCode, &b.Status, &b.TreeCount, &b.BearingCount, &b.Version, &b.CreatedAt, &b.UpdatedAt)
	return b, err
}

func (s *Service) ListBlocks(ctx context.Context, farmID, orchardID uuid.UUID) ([]Block, error) {
	if _, err := s.Get(ctx, farmID, orchardID); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, blockSelect+` WHERE ob.farm_id=$1 AND ob.orchard_id=$2 AND ob.deleted_at IS NULL
		ORDER BY ob.status, ob.name`, farmID, orchardID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Block, error) { return scanBlock(r) })
}

func (s *Service) GetBlock(ctx context.Context, farmID, orchardID, id uuid.UUID) (*Block, error) {
	b, err := scanBlock(s.db.QueryRow(ctx, blockSelect+` WHERE ob.farm_id=$1 AND ob.orchard_id=$2 AND ob.id=$3
		AND ob.deleted_at IS NULL`, farmID, orchardID, id))
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, httpx.ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &b, nil
}

type BlockInput struct {
	ID        *uuid.UUID `json:"id"`
	Name      string     `json:"name"`
	VarietyID *uuid.UUID `json:"variety_id"`
	// Tên giống người dùng gõ: tìm giống đã có (không phân biệt hoa thường), chưa có thì thêm mới.
	// Dùng khi variety_id trống, để máy đang mất mạng không phải tạo giống trước rồi mới lưu khu vực.
	VarietyName *string `json:"variety_name"`
	AreaHa      *string `json:"area_ha"`
	PlantedYear *int    `json:"planted_year"`
	// Khi sửa: không gửi hai trường này thì giữ nguyên giá trị cũ.
	PlantingAreaCode *string `json:"planting_area_code"`
	Status           *string `json:"status"`
	// Chỉ dùng khi tạo: số cây ban đầu.
	TreeCount    *int  `json:"tree_count"`
	BearingCount *int  `json:"bearing_count"`
	Version      int64 `json:"version"`
}

func (in *BlockInput) validate() error {
	in.Name = strings.TrimSpace(in.Name)
	d := map[string]string{}
	if in.Name == "" {
		d["name"] = "required"
	}
	if !validDecimal(in.AreaHa, false) {
		d["area_ha"] = "invalid_number"
	}
	if in.PlantedYear != nil && (*in.PlantedYear < 1950 || *in.PlantedYear > time.Now().Year()+1) {
		d["planted_year"] = "out_of_range"
	}
	if in.Status != nil && *in.Status != "ACTIVE" && *in.Status != "ARCHIVED" {
		d["status"] = "invalid"
	}
	if in.TreeCount != nil && *in.TreeCount < 0 {
		d["tree_count"] = "negative"
	}
	if in.BearingCount != nil && (*in.BearingCount < 0 || in.TreeCount == nil || *in.BearingCount > *in.TreeCount) {
		d["bearing_count"] = "invalid"
	}
	if len(d) > 0 {
		return httpx.Validation("Thông tin khu vực chưa hợp lệ", d)
	}
	return nil
}

func (s *Service) CreateBlock(ctx context.Context, farmID, orchardID uuid.UUID, in BlockInput) (*Block, error) {
	if err := in.validate(); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	status := "ACTIVE"
	if in.Status != nil {
		status = *in.Status
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		if err := ensureInFarm(ctx, tx, "orchards", farmID, orchardID, "orchard_id"); err != nil {
			return httpx.ErrNotFound
		}
		existed, err := claimID(ctx, tx, "orchard_blocks", farmID, id)
		if err != nil || existed {
			return err
		}
		variety, err := resolveVariety(ctx, tx, farmID, in)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `INSERT INTO orchard_blocks (id, farm_id, orchard_id, name, variety_id, area_ha,
			planted_year, planting_area_code, status) VALUES ($1,$2,$3,$4,$5,$6::numeric,$7,$8,$9)`,
			id, farmID, orchardID, in.Name, variety, nz(in.AreaHa), in.PlantedYear, nz(in.PlantingAreaCode), status); err != nil {
			return err
		}
		if in.TreeCount != nil {
			bearing := 0
			if in.BearingCount != nil {
				bearing = *in.BearingCount
			}
			_, err := tx.Exec(ctx, `INSERT INTO block_tree_counts (id, farm_id, block_id, effective_date, tree_count,
				bearing_count, reason) VALUES ($1,$2,$3,$4::date,$5,$6,'Số cây ban đầu')`,
				uuid.New(), farmID, id, s.today(), *in.TreeCount, bearing)
			return err
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.GetBlock(ctx, farmID, orchardID, id)
}

func (s *Service) UpdateBlock(ctx context.Context, farmID, orchardID, id uuid.UUID, in BlockInput) (*Block, error) {
	in.TreeCount, in.BearingCount = nil, nil // số cây đổi qua lịch sử số cây, không sửa trực tiếp
	if err := in.validate(); err != nil {
		return nil, err
	}
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		variety, err := resolveVariety(ctx, tx, farmID, in)
		if err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `UPDATE orchard_blocks SET name=$5, variety_id=$6, area_ha=$7::numeric, planted_year=$8,
			planting_area_code=CASE WHEN $11 THEN $9 ELSE planting_area_code END, status=COALESCE($10, status)
			WHERE farm_id=$1 AND orchard_id=$2 AND id=$3 AND version=$4 AND deleted_at IS NULL`,
			farmID, orchardID, id, in.Version, in.Name, variety, nz(in.AreaHa), in.PlantedYear, nz(in.PlantingAreaCode), in.Status,
			in.PlantingAreaCode != nil)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return errVersion // rollback cả giống vừa thêm
		}
		return nil
	})
	if errors.Is(err, errVersion) {
		if _, err := s.GetBlock(ctx, farmID, orchardID, id); err != nil {
			return nil, err
		}
	}
	if err != nil {
		return nil, err
	}
	return s.GetBlock(ctx, farmID, orchardID, id)
}

// resolveVariety trả id giống của khu vực từ variety_id hoặc variety_name (nil = chưa ghi giống).
func resolveVariety(ctx context.Context, tx pgx.Tx, farmID uuid.UUID, in BlockInput) (*uuid.UUID, error) {
	if in.VarietyID != nil {
		return in.VarietyID, ensureInFarm(ctx, tx, "varieties", farmID, *in.VarietyID, "variety_id")
	}
	name := nz(in.VarietyName)
	if name == nil {
		return nil, nil
	}
	// Hai máy cùng gõ một giống mới: khóa theo trang trại để không tạo trùng.
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('variety:' || $1::text, 0))`, farmID); err != nil {
		return nil, err
	}
	var id uuid.UUID
	err := tx.QueryRow(ctx, `SELECT id FROM varieties WHERE farm_id=$1 AND lower(name)=lower($2) AND deleted_at IS NULL
		ORDER BY created_at LIMIT 1`, farmID, *name).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		id = uuid.New()
		_, err = tx.Exec(ctx, `INSERT INTO varieties (id, farm_id, name) VALUES ($1,$2,$3)`, id, farmID, *name)
	}
	if err != nil {
		return nil, err
	}
	return &id, nil
}

type TreeCountInput struct {
	ID            *uuid.UUID `json:"id"`
	EffectiveDate string     `json:"effective_date"`
	TreeCount     int        `json:"tree_count"`
	BearingCount  int        `json:"bearing_count"`
	Reason        *string    `json:"reason"`
}

// AddTreeCount ghi một mốc số cây mới (cây chết, trồng dặm, bắt đầu cho trái).
func (s *Service) AddTreeCount(ctx context.Context, farmID, orchardID, blockID uuid.UUID, in TreeCountInput) (*TreeCount, error) {
	d := map[string]string{}
	if _, err := time.Parse(time.DateOnly, in.EffectiveDate); err != nil {
		d["effective_date"] = "invalid_date"
	}
	if in.TreeCount < 0 {
		d["tree_count"] = "negative"
	}
	if in.BearingCount < 0 || in.BearingCount > in.TreeCount {
		d["bearing_count"] = "invalid"
	}
	if len(d) > 0 {
		return nil, httpx.Validation("Số cây chưa hợp lệ", d)
	}
	if _, err := s.GetBlock(ctx, farmID, orchardID, blockID); err != nil {
		return nil, err
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	var tc TreeCount
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := claimID(ctx, tx, "block_tree_counts", farmID, id)
		if err != nil {
			return err
		}
		if existed {
			return tx.QueryRow(ctx, `SELECT id, block_id, effective_date::text, tree_count, bearing_count, reason, version, created_at
				FROM block_tree_counts WHERE id=$1`, id).
				Scan(&tc.ID, &tc.BlockID, &tc.EffectiveDate, &tc.TreeCount, &tc.BearingCount, &tc.Reason, &tc.Version, &tc.CreatedAt)
		}
		return tx.QueryRow(ctx, `INSERT INTO block_tree_counts (id, farm_id, block_id, effective_date, tree_count, bearing_count, reason)
			VALUES ($1,$2,$3,$4::date,$5,$6,$7)
			RETURNING id, block_id, effective_date::text, tree_count, bearing_count, reason, version, created_at`,
			id, farmID, blockID, in.EffectiveDate, in.TreeCount, in.BearingCount, nz(in.Reason)).
			Scan(&tc.ID, &tc.BlockID, &tc.EffectiveDate, &tc.TreeCount, &tc.BearingCount, &tc.Reason, &tc.Version, &tc.CreatedAt)
	})
	if err != nil {
		return nil, err
	}
	return &tc, nil
}

func (s *Service) ListTreeCounts(ctx context.Context, farmID, orchardID, blockID uuid.UUID) ([]TreeCount, error) {
	if _, err := s.GetBlock(ctx, farmID, orchardID, blockID); err != nil {
		return nil, err
	}
	rows, err := s.db.Query(ctx, `SELECT id, block_id, effective_date::text, tree_count, bearing_count, reason, version, created_at
		FROM block_tree_counts WHERE farm_id=$1 AND block_id=$2 AND deleted_at IS NULL
		ORDER BY effective_date DESC, created_at DESC`, farmID, blockID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (TreeCount, error) {
		var tc TreeCount
		err := r.Scan(&tc.ID, &tc.BlockID, &tc.EffectiveDate, &tc.TreeCount, &tc.BearingCount, &tc.Reason, &tc.Version, &tc.CreatedAt)
		return tc, err
	})
}

func (s *Service) ListVarieties(ctx context.Context, farmID uuid.UUID) ([]Variety, error) {
	rows, err := s.db.Query(ctx, `SELECT id, name, version FROM varieties WHERE farm_id=$1 AND deleted_at IS NULL ORDER BY name`, farmID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Variety])
}

type VarietyInput struct {
	ID   *uuid.UUID `json:"id"`
	Name string     `json:"name"`
}

func (s *Service) CreateVariety(ctx context.Context, farmID uuid.UUID, in VarietyInput) (*Variety, error) {
	name := strings.TrimSpace(in.Name)
	if name == "" {
		return nil, httpx.Validation("Vui lòng nhập tên giống", map[string]string{"name": "required"})
	}
	id := uuid.New()
	if in.ID != nil {
		id = *in.ID
	}
	var v Variety
	err := database.WithTx(ctx, s.db, func(tx pgx.Tx) error {
		existed, err := claimID(ctx, tx, "varieties", farmID, id)
		if err != nil {
			return err
		}
		if existed {
			return tx.QueryRow(ctx, `SELECT id, name, version FROM varieties WHERE id=$1`, id).Scan(&v.ID, &v.Name, &v.Version)
		}
		return tx.QueryRow(ctx, `INSERT INTO varieties (id, farm_id, name) VALUES ($1,$2,$3) RETURNING id, name, version`,
			id, farmID, name).Scan(&v.ID, &v.Name, &v.Version)
	})
	if err != nil {
		return nil, err
	}
	return &v, nil
}
