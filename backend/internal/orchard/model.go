// Package orchard quản lý vườn, khu vực và lịch sử số cây (WF-03, WF-04, WF-20).
package orchard

import (
	"time"

	"github.com/google/uuid"
)

type Status string

const (
	StatusActive   Status = "ACTIVE"
	StatusPaused   Status = "PAUSED"
	StatusArchived Status = "ARCHIVED"
)

// DisplayStatus là trạng thái hiển thị, tính ra từ Status và mùa vụ.
// PREPARING ("Chuẩn bị") = vườn ACTIVE và không có mùa vụ đang chạy (đã chốt 2026-12-14).
type DisplayStatus string

const (
	DisplayActive    DisplayStatus = "ACTIVE"
	DisplayPreparing DisplayStatus = "PREPARING"
	DisplayPaused    DisplayStatus = "PAUSED"
	DisplayArchived  DisplayStatus = "ARCHIVED"
)

type Orchard struct {
	ID               uuid.UUID     `json:"id"`
	FarmID           uuid.UUID     `json:"farm_id"`
	Code             *string       `json:"code"`
	Name             string        `json:"name"`
	PlantingAreaCode *string       `json:"planting_area_code"`
	AreaHa           *string       `json:"area_ha"`
	PlantedOn        *string       `json:"planted_on"`
	Address          *string       `json:"address"`
	Latitude         *string       `json:"latitude"`
	Longitude        *string       `json:"longitude"`
	Notes            *string       `json:"notes"`
	Status           Status        `json:"status"`
	DisplayStatus    DisplayStatus `json:"display_status"`
	CoverPhotoID     *uuid.UUID    `json:"cover_photo_id"`
	// Tổng cộng từ các khu vực (WF-20).
	BlockCount         int        `json:"block_count"`
	BlocksAreaHa       *string    `json:"blocks_area_ha"`
	TreeCount          int        `json:"tree_count"`
	BearingCount       int        `json:"bearing_count"`
	CurrentCropCycleID *uuid.UUID `json:"current_crop_cycle_id"`
	Version            int64      `json:"version"`
	CreatedAt          time.Time  `json:"created_at"`
	UpdatedAt          time.Time  `json:"updated_at"`
}

type Block struct {
	ID               uuid.UUID  `json:"id"`
	FarmID           uuid.UUID  `json:"farm_id"`
	OrchardID        uuid.UUID  `json:"orchard_id"`
	Name             string     `json:"name"`
	VarietyID        *uuid.UUID `json:"variety_id"`
	VarietyName      *string    `json:"variety_name"`
	AreaHa           *string    `json:"area_ha"`
	PlantedYear      *int       `json:"planted_year"`
	PlantingAreaCode *string    `json:"planting_area_code"`
	Status           string     `json:"status"`
	TreeCount        int        `json:"tree_count"`
	BearingCount     int        `json:"bearing_count"`
	Version          int64      `json:"version"`
	CreatedAt        time.Time  `json:"created_at"`
	UpdatedAt        time.Time  `json:"updated_at"`
}

type TreeCount struct {
	ID            uuid.UUID `json:"id"`
	BlockID       uuid.UUID `json:"block_id"`
	EffectiveDate string    `json:"effective_date"`
	TreeCount     int       `json:"tree_count"`
	BearingCount  int       `json:"bearing_count"`
	Reason        *string   `json:"reason"`
	Version       int64     `json:"version"`
	CreatedAt     time.Time `json:"created_at"`
}

type Variety struct {
	ID      uuid.UUID `json:"id"`
	Name    string    `json:"name"`
	Version int64     `json:"version"`
}
