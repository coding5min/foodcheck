package catalog

import (
	"context"
	"errors"
	"testing"
	"time"
)

type fakeRepo struct {
	rows []ProductRow
	err  error
}

func (f fakeRepo) List(context.Context) ([]ProductRow, error) { return f.rows, f.err }

func (f fakeRepo) GetBySlug(_ context.Context, slug string) (ProductRow, error) {
	if f.err != nil {
		return ProductRow{}, f.err
	}
	for _, r := range f.rows {
		if r.Slug == slug {
			return r, nil
		}
	}
	return ProductRow{}, ErrNotFound
}

func ptr(v float64) *float64 { return &v }

func baseRow(slug string) ProductRow {
	return ProductRow{
		Slug: slug, CategorySlug: "apple", CategoryNameKK: "Алма", CategoryNameRU: "Яблоко",
		NameKK: "Алма", NameRU: "Яблоко", BasisAmount: 100, BasisUnit: "g",
		SourceKind: "database", SourceName: "USDA", SourceRecord: "FDC 1", SourceURL: "https://example.org",
		SourceRetrieved: time.Date(2026, 12, 8, 0, 0, 0, 0, time.UTC),
	}
}

func TestSaltFromSodiumMg(t *testing.T) {
	cases := map[float64]float64{1: 0.0025, 46: 0.115, 400: 1, 0: 0}
	for mg, want := range cases {
		if got := SaltFromSodiumMg(mg); got != want {
			t.Errorf("SaltFromSodiumMg(%v) = %v, want %v", mg, got, want)
		}
	}
}

func TestSaltPrefersSourceValue(t *testing.T) {
	r := baseRow("chips")
	r.SaltG, r.SodiumMg = ptr(0.65), ptr(999)
	p := toProduct(r)
	if *p.Nutrients.Salt.Value != 0.65 || p.Nutrients.Salt.Method != MethodSource || p.Nutrients.Salt.SodiumMg != nil {
		t.Fatalf("salt = %+v, want source value 0.65", p.Nutrients.Salt)
	}
}

func TestSaltDerivedFromSodium(t *testing.T) {
	r := baseRow("yogurt")
	r.SodiumMg = ptr(46)
	s := toProduct(r).Nutrients.Salt
	if s.Value == nil || *s.Value != 0.115 || s.Method != MethodFromSodium || s.SodiumMg == nil || *s.SodiumMg != 46 || s.Unit != "g" {
		t.Fatalf("salt = %+v, want 0.115 g from 46 mg sodium", s)
	}
}

func TestMissingValuesStayNull(t *testing.T) {
	r := baseRow("unknown")
	r.EnergyKcal = ptr(52)
	n := toProduct(r).Nutrients
	if n.Sugar.Value != nil || n.Fat.Value != nil || n.Salt.Value != nil {
		t.Fatalf("missing values must be null: %+v", n)
	}
	if n.Sugar.Method != "" || n.Salt.Method != "" {
		t.Fatalf("missing values must have no method: %+v", n)
	}
	if n.Energy.Unit != "kcal" || n.Sugar.Unit != "g" {
		t.Fatalf("units: %+v", n)
	}
}

func TestZeroIsNotMissing(t *testing.T) {
	r := baseRow("cola")
	r.FatG = ptr(0)
	f := toProduct(r).Nutrients.Fat
	if f.Value == nil || *f.Value != 0 {
		t.Fatalf("zero must be kept as 0, got %+v", f)
	}
}

func TestGetRejectsBadSlugWithoutQuery(t *testing.T) {
	svc := NewService(fakeRepo{err: errors.New("must not be called")})
	for _, slug := range []string{"", "Upper", "a/b", "x' OR 1=1", string(make([]byte, 65))} {
		if _, err := svc.Get(context.Background(), slug); !errors.Is(err, ErrNotFound) {
			t.Errorf("Get(%q) err = %v, want ErrNotFound", slug, err)
		}
	}
}

func TestListAndGet(t *testing.T) {
	svc := NewService(fakeRepo{rows: []ProductRow{baseRow("a"), baseRow("b")}})
	list, err := svc.List(context.Background())
	if err != nil || len(list) != 2 {
		t.Fatalf("List = %v, %v", list, err)
	}
	p, err := svc.Get(context.Background(), "b")
	if err != nil || p.Slug != "b" || p.Source.RetrievedAt != "2026-12-08" || p.Basis.Unit != "g" {
		t.Fatalf("Get = %+v, %v", p, err)
	}
	if _, err := svc.Get(context.Background(), "zzz"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("missing slug err = %v", err)
	}
}
