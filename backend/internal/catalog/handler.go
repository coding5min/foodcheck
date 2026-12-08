package catalog

import (
	"context"
	"errors"
	"log/slog"
	"net/http"

	"github.com/gin-gonic/gin"
)

// Getter is what the HTTP layer needs from the service.
type Getter interface {
	List(ctx context.Context) ([]Product, error)
	Get(ctx context.Context, slug string) (Product, error)
}

type Handler struct {
	svc Getter
}

func NewHandler(svc Getter) *Handler {
	return &Handler{svc: svc}
}

// Register mounts the catalog routes on an /api/v1 group.
func (h *Handler) Register(g *gin.RouterGroup) {
	g.GET("/products", h.list)
	g.GET("/products/:slug", h.get)
}

type listResponse struct {
	Products []Product `json:"products"`
}

type errorResponse struct {
	Error string `json:"error"`
}

func (h *Handler) list(c *gin.Context) {
	products, err := h.svc.List(c.Request.Context())
	if err != nil {
		slog.Error("list products", "error", err)
		c.JSON(http.StatusInternalServerError, errorResponse{Error: "internal_error"})
		return
	}
	c.JSON(http.StatusOK, listResponse{Products: products})
}

func (h *Handler) get(c *gin.Context) {
	p, err := h.svc.Get(c.Request.Context(), c.Param("slug"))
	switch {
	case errors.Is(err, ErrNotFound):
		c.JSON(http.StatusNotFound, errorResponse{Error: "product_not_found"})
	case err != nil:
		slog.Error("get product", "slug", c.Param("slug"), "error", err)
		c.JSON(http.StatusInternalServerError, errorResponse{Error: "internal_error"})
	default:
		c.JSON(http.StatusOK, p)
	}
}
