// Package integration runs migrations, seed and the repository against a real
// PostgreSQL. Skipped unless TEST_DATABASE_URL is set, e.g.
//
//	TEST_DATABASE_URL=postgres://foodcheck:foodcheck@localhost:5433/foodcheck_test?sslmode=disable go test ./...
//
// WARNING: the test drops and recreates the public schema of that database.
package integration

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"foodcheck/backend/internal/catalog"
	"foodcheck/backend/internal/database"
	"foodcheck/backend/internal/httpserver"
)

func TestCatalogOnCleanDatabase(t *testing.T) {
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()

	pool, err := database.Connect(ctx, url, 20*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()
	if _, err := pool.Exec(ctx, `DROP SCHEMA public CASCADE; CREATE SCHEMA public;`); err != nil {
		t.Fatal(err)
	}

	// First start: migrations applied, seed inserted.
	applied, err := database.Migrate(ctx, pool)
	if err != nil || len(applied) == 0 {
		t.Fatalf("first migrate: %v %v", applied, err)
	}
	if err := database.Seed(ctx, pool); err != nil {
		t.Fatal(err)
	}
	// Second and third start: nothing new, seed is idempotent.
	for i := 0; i < 2; i++ {
		applied, err = database.Migrate(ctx, pool)
		if err != nil || len(applied) != 0 {
			t.Fatalf("repeat migrate: %v %v", applied, err)
		}
		if err := database.Seed(ctx, pool); err != nil {
			t.Fatal(err)
		}
	}
	var products, categories int
	if err := pool.QueryRow(ctx, `SELECT (SELECT count(*) FROM products), (SELECT count(*) FROM categories)`).Scan(&products, &categories); err != nil {
		t.Fatal(err)
	}
	if products != 6 || categories != 6 {
		t.Fatalf("after 3 seeds: %d products, %d categories; want 6 and 6", products, categories)
	}

	svc := catalog.NewService(catalog.NewPgRepository(pool))
	router := httpserver.NewRouter(pool, catalog.NewHandler(svc))

	w := httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/v1/products", nil))
	var list struct{ Products []catalog.Product }
	if err := json.Unmarshal(w.Body.Bytes(), &list); err != nil || w.Code != 200 {
		t.Fatalf("list: %d %v", w.Code, err)
	}
	seen := map[string]bool{}
	for _, p := range list.Products {
		seen[p.Category.Slug] = true
		if p.Source.URL == "" || p.Source.Record == "" {
			t.Errorf("%s: missing source", p.Slug)
		}
	}
	for _, c := range []string{"chips", "chocolate", "soda", "apple", "banana", "yogurt"} {
		if !seen[c] {
			t.Errorf("category %s has no product", c)
		}
	}

	get := func(slug string) catalog.Product {
		w := httptest.NewRecorder()
		router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/v1/products/"+slug, nil))
		if w.Code != 200 {
			t.Fatalf("%s: %d", slug, w.Code)
		}
		var p catalog.Product
		_ = json.Unmarshal(w.Body.Bytes(), &p)
		return p
	}
	cola := get("coca-cola-original")
	if cola.Basis.Unit != "ml" || *cola.Nutrients.Sugar.Value != 10.6 {
		t.Errorf("cola: %+v", cola)
	}
	yog := get("yogurt-plain-whole-milk-usda")
	if yog.Nutrients.Salt.Method != catalog.MethodFromSodium || *yog.Nutrients.Salt.Value != 0.115 {
		t.Errorf("yogurt salt: %+v", yog.Nutrients.Salt)
	}
	chips := get("lays-chips-nature")
	if chips.Nutrients.Salt.Method != catalog.MethodSource || *chips.Nutrients.Salt.Value != 0.65 || chips.Source.LabelImageURL == nil {
		t.Errorf("chips: %+v", chips)
	}

	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/healthz", nil))
	if w.Code != 200 {
		t.Errorf("healthz: %d", w.Code)
	}
}
