package catalog

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
)

func newTestRouter(repo Repository) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	NewHandler(NewService(repo)).Register(r.Group("/api/v1"))
	return r
}

func do(r http.Handler, path string) *httptest.ResponseRecorder {
	w := httptest.NewRecorder()
	r.ServeHTTP(w, httptest.NewRequest(http.MethodGet, path, nil))
	return w
}

func TestHandlerList(t *testing.T) {
	cola := baseRow("coca-cola-original")
	cola.BasisUnit = "ml"
	cola.SugarG = ptr(10.6)
	w := do(newTestRouter(fakeRepo{rows: []ProductRow{baseRow("apple-raw-usda"), cola}}), "/api/v1/products")
	if w.Code != http.StatusOK {
		t.Fatalf("status %d", w.Code)
	}
	var body struct {
		Products []map[string]any `json:"products"`
	}
	if err := json.Unmarshal(w.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if len(body.Products) != 2 {
		t.Fatalf("got %d products", len(body.Products))
	}
	basis := body.Products[1]["basis"].(map[string]any)
	if basis["unit"] != "ml" || basis["amount"].(float64) != 100 {
		t.Fatalf("basis = %v", basis)
	}
	sugar := body.Products[0]["nutrients"].(map[string]any)["sugar"].(map[string]any)
	if v, ok := sugar["value"]; !ok || v != nil {
		t.Fatalf("missing sugar must serialise as null, got %v", sugar)
	}
}

func TestHandlerEmptyListIsArray(t *testing.T) {
	w := do(newTestRouter(fakeRepo{rows: []ProductRow{}}), "/api/v1/products")
	if w.Body.String() != `{"products":[]}` {
		t.Fatalf("body = %s", w.Body.String())
	}
}

func TestHandlerGet(t *testing.T) {
	r := newTestRouter(fakeRepo{rows: []ProductRow{baseRow("banana-raw-usda")}})
	if w := do(r, "/api/v1/products/banana-raw-usda"); w.Code != http.StatusOK {
		t.Fatalf("status %d: %s", w.Code, w.Body)
	}
	w := do(r, "/api/v1/products/nope")
	if w.Code != http.StatusNotFound || w.Body.String() != `{"error":"product_not_found"}` {
		t.Fatalf("404 expected, got %d %s", w.Code, w.Body)
	}
	if w := do(r, "/api/v1/products/BAD%20SLUG"); w.Code != http.StatusNotFound {
		t.Fatalf("bad slug: %d", w.Code)
	}
}

type failingRepo struct{}

func (failingRepo) List(context.Context) ([]ProductRow, error) { return nil, errors.New("db down") }
func (failingRepo) GetBySlug(context.Context, string) (ProductRow, error) {
	return ProductRow{}, errors.New("db down")
}

func TestHandlerInternalError(t *testing.T) {
	r := newTestRouter(failingRepo{})
	for _, p := range []string{"/api/v1/products", "/api/v1/products/apple"} {
		if w := do(r, p); w.Code != http.StatusInternalServerError || w.Body.String() != `{"error":"internal_error"}` {
			t.Fatalf("%s: %d %s", p, w.Code, w.Body)
		}
	}
}
