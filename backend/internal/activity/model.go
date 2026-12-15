// Package activity ghi hoạt động canh tác (WF-07, WF-25): nháp/xác nhận, nhiều vườn,
// xuất kho vật tư và ghi chi phí theo vườn khi xác nhận (ADR-017).
package activity

import (
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"
)

type Target struct {
	OrchardID   uuid.UUID       `json:"orchard_id"`
	OrchardName string          `json:"orchard_name"`
	BlockID     *uuid.UUID      `json:"block_id"`
	BlockName   *string         `json:"block_name"`
	CropCycleID *uuid.UUID      `json:"crop_cycle_id"`
	Share       decimal.Decimal `json:"share"`
}

type ProductLine struct {
	ID           uuid.UUID        `json:"id"`
	ProductID    uuid.UUID        `json:"product_id"`
	ProductName  string           `json:"product_name"`
	Quantity     decimal.Decimal  `json:"quantity"`
	UnitID       uuid.UUID        `json:"unit_id"`
	UnitCode     string           `json:"unit_code"`
	BaseQuantity decimal.Decimal  `json:"base_quantity"`
	BaseUnitCode string           `json:"base_unit_code"`
	WaterLiters  *decimal.Decimal `json:"water_liters"`
	DosageNote   *string          `json:"dosage_note"`
	PHIDays      *int             `json:"phi_days"`
	// Chi phí vật tư: giá bình quân kho do server tính (null khi còn nháp).
	CostVND *decimal.Decimal `json:"cost_vnd"`
}

type LaborLine struct {
	ID          uuid.UUID       `json:"id"`
	Description *string         `json:"description"`
	Workdays    decimal.Decimal `json:"workdays"`
	RateVND     decimal.Decimal `json:"rate_vnd"`
	AmountVND   decimal.Decimal `json:"amount_vnd"`
}

type Activity struct {
	ID               uuid.UUID     `json:"id"`
	FarmID           uuid.UUID     `json:"farm_id"`
	ActivityTypeID   uuid.UUID     `json:"activity_type_id"`
	ActivityTypeCode string        `json:"activity_type_code"`
	ActivityTypeName string        `json:"activity_type_name"`
	PerformedOn      string        `json:"performed_on"`
	Status           string        `json:"status"`
	PerformedBy      *string       `json:"performed_by"`
	TargetNote       *string       `json:"target_note"`
	Notes            *string       `json:"notes"`
	GrowthStageID    *uuid.UUID    `json:"growth_stage_template_id"`
	GrowthStageName  *string       `json:"growth_stage_name"`
	CancelReason     *string       `json:"cancel_reason"`
	ReplacesID       *uuid.UUID    `json:"replaces_id"`
	ConfirmedAt      *time.Time    `json:"confirmed_at"`
	Targets          []Target      `json:"targets"`
	Products         []ProductLine `json:"products"`
	Labors           []LaborLine   `json:"labors"`
	// Thời gian cách ly lớn nhất của các thuốc đã dùng (từ thông tin thuốc BVTV).
	PHIDays         *int             `json:"phi_days"`
	MaterialCostVND *decimal.Decimal `json:"material_cost_vnd"`
	LaborCostVND    *decimal.Decimal `json:"labor_cost_vnd"`
	TotalCostVND    *decimal.Decimal `json:"total_cost_vnd"`
	Version         int64            `json:"version"`
	CreatedAt       time.Time        `json:"created_at"`
	UpdatedAt       time.Time        `json:"updated_at"`
}

type TargetInput struct {
	OrchardID uuid.UUID  `json:"orchard_id"`
	BlockID   *uuid.UUID `json:"block_id"`
	// Tỷ lệ chia (0–1). Bỏ trống thì chia theo diện tích, không có diện tích thì chia đều.
	Share *string `json:"share"`
}

type ProductInput struct {
	ProductID   uuid.UUID `json:"product_id"`
	Quantity    string    `json:"quantity"`
	UnitID      uuid.UUID `json:"unit_id"`
	WaterLiters *string   `json:"water_liters"`
	DosageNote  *string   `json:"dosage_note"`
}

type LaborInput struct {
	Description *string `json:"description"`
	Workdays    string  `json:"workdays"`
	RateVND     string  `json:"rate_vnd"`
}

type Input struct {
	ID             *uuid.UUID     `json:"id"`
	ActivityTypeID uuid.UUID      `json:"activity_type_id"`
	PerformedOn    string         `json:"performed_on"`
	PerformedBy    *string        `json:"performed_by"`
	TargetNote     *string        `json:"target_note"`
	Notes          *string        `json:"notes"`
	GrowthStageID  *uuid.UUID     `json:"growth_stage_template_id"`
	Targets        []TargetInput  `json:"targets"`
	Products       []ProductInput `json:"products"`
	Labors         []LaborInput   `json:"labors"`
	// ReplacesID: bản này thay cho một hoạt động đã xác nhận bị hủy ("Sửa" = hủy + tạo mới).
	ReplacesID *uuid.UUID `json:"replaces_id"`
	Confirm    bool       `json:"confirm"`
	Version    int64      `json:"version"`
}
