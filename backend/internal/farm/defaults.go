package farm

// Danh mục mặc định tạo sẵn khi tạo trang trại (WF-21). Chủ vườn có thể đổi ở WF-17.

type codeName struct{ Code, Name string }

// Mã giai đoạn sinh trưởng sầu riêng (ADR mục 4).
var defaultGrowthStages = []codeName{
	{"POST_HARVEST", "Sau thu hoạch"},
	{"VEGETATIVE_GROWTH", "Phục hồi, sinh trưởng"},
	{"FLOWERING_PREPARATION", "Chuẩn bị làm bông"},
	{"FLOWER_INDUCTION", "Kích thích ra hoa"},
	{"FLOWERING", "Ra hoa"},
	{"FRUIT_SET", "Đậu trái"},
	{"FRUIT_DEVELOPMENT", "Phát triển trái"},
	{"PRE_HARVEST", "Trước thu hoạch"},
	{"HARVEST", "Thu hoạch"},
}

// Loại hoạt động mặc định (ADR mục 3, bổ sung v1.3).
var defaultActivityTypes = []codeName{
	{"SPRAY", "Phun thuốc"},
	{"FERTILIZE", "Bón phân"},
	{"PRUNE", "Tỉa cành"},
	{"IRRIGATE", "Tưới nước"},
	{"WEED", "Làm cỏ"},
	{"ROOT_TREATMENT", "Xử lý gốc"},
	{"FLOWERING_PREPARATION", "Chuẩn bị làm bông"},
	{"FLOWER_INDUCTION", "Kích thích ra hoa"},
	{"OTHER", "Khác"},
}

var defaultProductCategories = []codeName{
	{"PESTICIDE", "Thuốc BVTV"},
	{"FERTILIZER", "Phân bón"},
	{"GROWTH_REGULATOR", "Chất điều hòa sinh trưởng"},
	{"TOOL", "Dụng cụ"},
	{"OTHER", "Khác"},
}

// Phân loại thu hoạch cấu hình được, không cố định A/B/C (ADR mục 4).
var defaultHarvestGrades = []string{"Loại 1", "Loại 2", "Dạt / Kem", "Hàng xô"}
