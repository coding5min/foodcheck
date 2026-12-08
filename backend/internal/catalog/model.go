// Package catalog serves the product catalog: HTTP handler → service → repository.
package catalog

import "time"

// ProductRow is one products row joined with its category, as stored in PostgreSQL.
// Pointer fields are NULL when the source has no value.
type ProductRow struct {
	Slug            string
	CategorySlug    string
	CategoryNameKK  string
	CategoryNameRU  string
	CategoryIcon    string
	NameKK          string
	NameRU          string
	Brand           *string
	BasisAmount     float64
	BasisUnit       string
	SugarG          *float64
	FatG            *float64
	EnergyKcal      *float64
	SaltG           *float64
	SodiumMg        *float64
	SourceKind      string
	SourceName      string
	SourceRecord    string
	SourceURL       string
	LabelImageURL   *string
	SourceNoteKK    string
	SourceNoteRU    string
	SourceRetrieved time.Time
}

// Localized holds Kazakh and Russian text.
type Localized struct {
	KK string `json:"kk"`
	RU string `json:"ru"`
}

type Category struct {
	Slug string    `json:"slug"`
	Name Localized `json:"name"`
	Icon string    `json:"icon"`
}

type Basis struct {
	Amount float64 `json:"amount"`
	Unit   string  `json:"unit"` // "g" or "ml"
}

// Nutrient is one measured value. Value is null when the source has no data.
type Nutrient struct {
	Value *float64 `json:"value"`
	Unit  string   `json:"unit"`
	// Method tells how the value was obtained: "source" (as given), or
	// "sodium_x2.5" (salt computed from sodium). Empty when Value is null.
	Method string `json:"method,omitempty"`
	// SodiumMg is the source sodium value when salt was computed from it.
	SodiumMg *float64 `json:"sodiumMg,omitempty"`
}

type Nutrients struct {
	Sugar  Nutrient `json:"sugar"`
	Salt   Nutrient `json:"salt"`
	Fat    Nutrient `json:"fat"`
	Energy Nutrient `json:"energy"`
}

type Source struct {
	Kind          string    `json:"kind"` // "label" or "database"
	Name          string    `json:"name"`
	Record        string    `json:"record"`
	URL           string    `json:"url"`
	LabelImageURL *string   `json:"labelImageUrl"`
	Note          Localized `json:"note"`
	RetrievedAt   string    `json:"retrievedAt"` // YYYY-MM-DD
}

// Product is the API representation of one catalog sample.
type Product struct {
	Slug      string    `json:"slug"`
	Category  Category  `json:"category"`
	Name      Localized `json:"name"`
	Brand     *string   `json:"brand"`
	Basis     Basis     `json:"basis"`
	Nutrients Nutrients `json:"nutrients"`
	Source    Source    `json:"source"`
}
