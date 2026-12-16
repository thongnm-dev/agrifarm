package inventory

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/shopspring/decimal"

	"github.com/thongnm-dev/agrifarm/backend/internal/auth"
	"github.com/thongnm-dev/agrifarm/backend/internal/farm"
	"github.com/thongnm-dev/agrifarm/backend/internal/platform/httpx"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/products", h.listProducts)
	g.POST("/products", h.createProduct)
	g.GET("/products/suggest-unit", h.suggestUnit)
	g.GET("/products/duplicates", h.duplicates)
	g.POST("/products/:productId/merge", h.mergeProduct)
	g.GET("/products/:productId", h.getProduct)
	g.PUT("/products/:productId", h.updateProduct)
	g.GET("/products/:productId/movements", h.movements)
	g.GET("/stock", h.stock)
	g.POST("/stock-counts", h.stockCount)
	g.GET("/purchases", h.listPurchases)
	g.POST("/purchases", h.createPurchase)
	g.GET("/purchases/:purchaseId", h.getPurchase)
	g.PUT("/purchases/:purchaseId", h.updatePurchase)
	g.POST("/purchases/:purchaseId/confirm", h.confirmPurchase)
	g.POST("/purchases/:purchaseId/cancel", h.cancelPurchase)
	g.POST("/purchases/:purchaseId/payments", h.addSupplierPayment)
	g.DELETE("/purchases/:purchaseId/payments/:paymentId", h.deleteSupplierPayment)
	g.GET("/warehouses", h.warehouses)
	g.POST("/warehouses", h.createWarehouse)
	g.PUT("/warehouses/:warehouseId", h.updateWarehouse)
	g.GET("/stock/lots", h.lots)
	g.POST("/stock-transfers", h.transfer)
	g.GET("/purchase-orders", h.listOrders)
	g.POST("/purchase-orders", h.createOrder)
	g.GET("/purchase-orders/:orderId", h.getOrder)
	g.PUT("/purchase-orders/:orderId", h.updateOrder)
	g.POST("/purchase-orders/:orderId/cancel", h.cancelOrder)
	g.POST("/purchase-orders/:orderId/receive", h.receiveOrder)
	g.GET("/suppliers", h.suppliers)
	g.POST("/suppliers", h.createSupplier)
	g.PUT("/suppliers/:supplierId", h.updateSupplier)
}

func param(c *gin.Context, name string) (uuid.UUID, bool) {
	v, err := uuid.Parse(c.Param(name))
	if err != nil {
		httpx.Abort(c, httpx.ErrNotFound)
		return uuid.Nil, false
	}
	return v, true
}

func respond(c *gin.Context, status int, v any, err error) {
	if err != nil {
		httpx.Abort(c, err)
		return
	}
	c.JSON(status, v)
}

// hideMoney ẩn số tiền với vai trò không được xem tài chính (công nhân, ADR mục 5).
func hideMoney(m *farm.Membership, items []Product) {
	if m.Role.Can(farm.PermViewFinance) {
		return
	}
	for i := range items {
		items[i].AvgCost, items[i].StockValue, items[i].LastReceiptCost = decimal.Zero, decimal.Zero, nil
	}
}

func (h *Handler) listProducts(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.ListProducts(c, m.FarmID, c.Query("include_archived") == "true")
	if err == nil {
		hideMoney(m, items)
	}
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) suggestUnit(c *gin.Context) {
	if _, ok := farm.Require(c, farm.PermRead); !ok {
		return
	}
	code := SuggestBaseUnit(c.Query("category_code"), c.Query("formulation"))
	c.JSON(http.StatusOK, gin.H{"unit_code": code, "unit_id": systemUnitIDs[code]})
}

func (h *Handler) getProduct(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	id, ok := param(c, "productId")
	if !ok {
		return
	}
	p, err := h.svc.GetProduct(c, m.FarmID, id)
	if err == nil {
		items := []Product{*p}
		hideMoney(m, items)
		p = &items[0]
	}
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) createProduct(c *gin.Context) {
	// Công nhân cũng được thêm sản phẩm mới khi ghi hoạt động (WF-08).
	m, ok := farm.Require(c, farm.PermWriteDraft)
	if !ok {
		return
	}
	var in ProductInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.CreateProduct(c, m.FarmID, in)
	respond(c, http.StatusCreated, p, err)
}

func (h *Handler) updateProduct(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "productId")
	if !ok {
		return
	}
	var in ProductInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.UpdateProduct(c, m.FarmID, id, in)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) movements(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	id, ok := param(c, "productId")
	if !ok {
		return
	}
	items, err := h.svc.Movements(c, m.FarmID, id)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) stock(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	var wh *uuid.UUID
	if v := c.Query("warehouse_id"); v != "" {
		id, err := uuid.Parse(v)
		if err != nil {
			httpx.Abort(c, httpx.Validation("warehouse_id không hợp lệ", map[string]string{"warehouse_id": "invalid"}))
			return
		}
		wh = &id
	}
	st, err := h.svc.Stock(c, m.FarmID, wh)
	if err == nil {
		hideMoney(m, st.Items)
	}
	respond(c, http.StatusOK, st, err)
}

func (h *Handler) stockCount(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in StockCountInput
	if !httpx.Bind(c, &in) {
		return
	}
	mv, err := h.svc.StockCount(c, m.FarmID, in)
	respond(c, http.StatusCreated, mv, err)
}

func (h *Handler) listPurchases(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	items, err := h.svc.ListPurchases(c, m.FarmID, 50)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) getPurchase(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	p, err := h.svc.GetPurchase(c, m.FarmID, id)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) createPurchase(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in PurchaseInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.SavePurchase(c, m.FarmID, auth.UserID(c), in)
	respond(c, http.StatusCreated, p, err)
}

func (h *Handler) updatePurchase(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	var in PurchaseInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.UpdatePurchase(c, m.FarmID, id, in)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) confirmPurchase(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	p, err := h.svc.ConfirmPurchase(c, m.FarmID, id)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) cancelPurchase(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	p, err := h.svc.CancelPurchase(c, m.FarmID, id)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) duplicates(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	groups, err := h.svc.Duplicates(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": groups}, err)
}

// mergeProduct: gộp danh mục trùng là quyền của chủ trang trại (ADR mục 5).
func (h *Handler) mergeProduct(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermManageFarm)
	if !ok {
		return
	}
	id, ok := param(c, "productId")
	if !ok {
		return
	}
	var in MergeInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.MergeProduct(c, m.FarmID, m.UserID, id, in)
	respond(c, http.StatusOK, p, err)
}

func (h *Handler) addSupplierPayment(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	var in SupplierPaymentInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.AddSupplierPayment(c, m.FarmID, id, in)
	respond(c, http.StatusCreated, p, err)
}

func (h *Handler) deleteSupplierPayment(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "purchaseId")
	if !ok {
		return
	}
	pid, ok := param(c, "paymentId")
	if !ok {
		return
	}
	p, err := h.svc.DeleteSupplierPayment(c, m.FarmID, id, pid)
	respond(c, http.StatusOK, p, err)
}

// Danh mục nhà cung cấp: ai cũng đọc được (chọn khi nhập kho), quản lý trở lên mới thêm/sửa.
func (h *Handler) suppliers(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.Suppliers(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) createSupplier(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in SupplierInput
	if !httpx.Bind(c, &in) {
		return
	}
	sp, err := h.svc.CreateSupplier(c, m.FarmID, in)
	respond(c, http.StatusCreated, sp, err)
}

func (h *Handler) updateSupplier(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "supplierId")
	if !ok {
		return
	}
	var in SupplierInput
	if !httpx.Bind(c, &in) {
		return
	}
	sp, err := h.svc.UpdateSupplier(c, m.FarmID, id, in)
	respond(c, http.StatusOK, sp, err)
}

// Kho: ai cũng xem được (chọn kho khi ghi), quản lý trở lên mới thêm/sửa và chuyển kho.
func (h *Handler) warehouses(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	items, err := h.svc.Warehouses(c, m.FarmID)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) createWarehouse(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in WarehouseInput
	if !httpx.Bind(c, &in) {
		return
	}
	w, err := h.svc.CreateWarehouse(c, m.FarmID, in)
	respond(c, http.StatusCreated, w, err)
}

func (h *Handler) updateWarehouse(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "warehouseId")
	if !ok {
		return
	}
	var in WarehouseInput
	if !httpx.Bind(c, &in) {
		return
	}
	w, err := h.svc.UpdateWarehouse(c, m.FarmID, id, in)
	respond(c, http.StatusOK, w, err)
}

// lots: lô còn hàng và hạn dùng (không có số tiền nên mọi vai trò đều xem được).
func (h *Handler) lots(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermRead)
	if !ok {
		return
	}
	var f LotFilter
	for key, dst := range map[string]**uuid.UUID{"warehouse_id": &f.WarehouseID, "product_id": &f.ProductID} {
		if v := c.Query(key); v != "" {
			id, err := uuid.Parse(v)
			if err != nil {
				httpx.Abort(c, httpx.Validation(key+" không hợp lệ", map[string]string{key: "invalid"}))
				return
			}
			*dst = &id
		}
	}
	if v := c.Query("expiring_within_days"); v != "" {
		n, err := strconv.Atoi(v)
		if err != nil || n < 0 || n > 3650 {
			httpx.Abort(c, httpx.Validation("Số ngày không hợp lệ", map[string]string{"expiring_within_days": "invalid"}))
			return
		}
		f.ExpiringDays = &n
	}
	items, err := h.svc.Lots(c, m.FarmID, f)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) transfer(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in TransferInput
	if !httpx.Bind(c, &in) {
		return
	}
	t, err := h.svc.Transfer(c, m.FarmID, in)
	respond(c, http.StatusCreated, t, err)
}

// Đơn đặt hàng có số tiền: xem cần quyền tài chính, ghi cần quản lý trở lên.
func (h *Handler) listOrders(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	status := c.Query("status")
	switch status {
	case "", "OPEN", OrderDraft, OrderOrdered, OrderPartial, OrderReceived, OrderCancelled:
	default:
		httpx.Abort(c, httpx.Validation("Trạng thái không hợp lệ", map[string]string{"status": "invalid"}))
		return
	}
	items, err := h.svc.ListOrders(c, m.FarmID, status)
	respond(c, http.StatusOK, gin.H{"items": items}, err)
}

func (h *Handler) getOrder(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermViewFinance)
	if !ok {
		return
	}
	id, ok := param(c, "orderId")
	if !ok {
		return
	}
	o, err := h.svc.GetOrder(c, m.FarmID, id)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) createOrder(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	var in OrderInput
	if !httpx.Bind(c, &in) {
		return
	}
	o, err := h.svc.SaveOrder(c, m.FarmID, auth.UserID(c), in)
	respond(c, http.StatusCreated, o, err)
}

func (h *Handler) updateOrder(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "orderId")
	if !ok {
		return
	}
	var in OrderInput
	if !httpx.Bind(c, &in) {
		return
	}
	o, err := h.svc.UpdateOrder(c, m.FarmID, id, in)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) cancelOrder(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "orderId")
	if !ok {
		return
	}
	o, err := h.svc.CancelOrder(c, m.FarmID, id)
	respond(c, http.StatusOK, o, err)
}

func (h *Handler) receiveOrder(c *gin.Context) {
	m, ok := farm.Require(c, farm.PermConfirm)
	if !ok {
		return
	}
	id, ok := param(c, "orderId")
	if !ok {
		return
	}
	var in ReceiveInput
	if !httpx.Bind(c, &in) {
		return
	}
	p, err := h.svc.Receive(c, m.FarmID, auth.UserID(c), id, in)
	respond(c, http.StatusCreated, p, err)
}
