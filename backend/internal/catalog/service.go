package catalog

import (
	"context"
	"math"
	"regexp"
)

// SaltPerSodium is the conversion factor salt (NaCl) = sodium × 2.5
// (Regulation (EU) No 1169/2011, Annex I; 58.44 / 22.99 ≈ 2.54, rounded to 2.5).
const SaltPerSodium = 2.5

const (
	MethodSource     = "source"
	MethodFromSodium = "sodium_x2.5"
	unitGram         = "g"
	unitKilocalorie  = "kcal"
)

var slugPattern = regexp.MustCompile(`^[a-z0-9-]{1,64}$`)

// Service turns stored rows into API products (derives salt from sodium, etc.).
type Service struct {
	repo Repository
}

func NewService(repo Repository) *Service {
	return &Service{repo: repo}
}

func (s *Service) List(ctx context.Context) ([]Product, error) {
	rows, err := s.repo.List(ctx)
	if err != nil {
		return nil, err
	}
	out := make([]Product, 0, len(rows))
	for _, r := range rows {
		out = append(out, toProduct(r))
	}
	return out, nil
}

func (s *Service) Get(ctx context.Context, slug string) (Product, error) {
	if !slugPattern.MatchString(slug) {
		return Product{}, ErrNotFound
	}
	row, err := s.repo.GetBySlug(ctx, slug)
	if err != nil {
		return Product{}, err
	}
	return toProduct(row), nil
}

func toProduct(r ProductRow) Product {
	return Product{
		Slug: r.Slug,
		Category: Category{
			Slug: r.CategorySlug,
			Name: Localized{KK: r.CategoryNameKK, RU: r.CategoryNameRU},
			Icon: r.CategoryIcon,
		},
		Name:  Localized{KK: r.NameKK, RU: r.NameRU},
		Brand: r.Brand,
		Basis: Basis{Amount: r.BasisAmount, Unit: r.BasisUnit},
		Nutrients: Nutrients{
			Sugar:  sourced(r.SugarG, unitGram),
			Salt:   salt(r.SaltG, r.SodiumMg),
			Fat:    sourced(r.FatG, unitGram),
			Energy: sourced(r.EnergyKcal, unitKilocalorie),
		},
		Source: Source{
			Kind:          r.SourceKind,
			Name:          r.SourceName,
			Record:        r.SourceRecord,
			URL:           r.SourceURL,
			LabelImageURL: r.LabelImageURL,
			Note:          Localized{KK: r.SourceNoteKK, RU: r.SourceNoteRU},
			RetrievedAt:   r.SourceRetrieved.Format("2006-01-02"),
		},
	}
}

func sourced(v *float64, unit string) Nutrient {
	n := Nutrient{Value: v, Unit: unit}
	if v != nil {
		n.Method = MethodSource
	}
	return n
}

// salt prefers the salt value given by the source. If only sodium (mg) is
// known, salt in grams is computed as sodium_mg × 2.5 / 1000.
func salt(saltG, sodiumMg *float64) Nutrient {
	if saltG != nil {
		return sourced(saltG, unitGram)
	}
	if sodiumMg != nil {
		v := SaltFromSodiumMg(*sodiumMg)
		na := *sodiumMg
		return Nutrient{Value: &v, Unit: unitGram, Method: MethodFromSodium, SodiumMg: &na}
	}
	return Nutrient{Unit: unitGram}
}

// SaltFromSodiumMg converts sodium in milligrams to salt in grams.
func SaltFromSodiumMg(mg float64) float64 {
	// mg × 2.5 = salt in mg; /1000 = grams. Rounded to 0.0001 g to drop float noise.
	return math.Round(mg*SaltPerSodium*10) / 10000
}
