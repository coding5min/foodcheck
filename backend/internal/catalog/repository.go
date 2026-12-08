package catalog

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// ErrNotFound is returned when no product has the requested slug.
var ErrNotFound = errors.New("product not found")

// Repository reads catalog rows from storage.
type Repository interface {
	List(ctx context.Context) ([]ProductRow, error)
	GetBySlug(ctx context.Context, slug string) (ProductRow, error)
}

type PgRepository struct {
	pool *pgxpool.Pool
}

func NewPgRepository(pool *pgxpool.Pool) *PgRepository {
	return &PgRepository{pool: pool}
}

const selectProducts = `
SELECT p.slug, c.slug, c.name_kk, c.name_ru, c.icon,
       p.name_kk, p.name_ru, p.brand,
       p.basis_amount::float8, p.basis_unit,
       p.sugar_g::float8, p.fat_g::float8, p.energy_kcal::float8, p.salt_g::float8, p.sodium_mg::float8,
       p.source_kind, p.source_name, p.source_record, p.source_url, p.label_image_url,
       p.source_note_kk, p.source_note_ru, p.source_retrieved
FROM products p
JOIN categories c ON c.slug = p.category_slug`

func scanRow(row pgx.Row) (ProductRow, error) {
	var r ProductRow
	err := row.Scan(
		&r.Slug, &r.CategorySlug, &r.CategoryNameKK, &r.CategoryNameRU, &r.CategoryIcon,
		&r.NameKK, &r.NameRU, &r.Brand,
		&r.BasisAmount, &r.BasisUnit,
		&r.SugarG, &r.FatG, &r.EnergyKcal, &r.SaltG, &r.SodiumMg,
		&r.SourceKind, &r.SourceName, &r.SourceRecord, &r.SourceURL, &r.LabelImageURL,
		&r.SourceNoteKK, &r.SourceNoteRU, &r.SourceRetrieved,
	)
	return r, err
}

func (r *PgRepository) List(ctx context.Context) ([]ProductRow, error) {
	rows, err := r.pool.Query(ctx, selectProducts+` ORDER BY c.sort_order, p.sort_order, p.slug`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []ProductRow{}
	for rows.Next() {
		row, err := scanRow(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, row)
	}
	return out, rows.Err()
}

func (r *PgRepository) GetBySlug(ctx context.Context, slug string) (ProductRow, error) {
	row, err := scanRow(r.pool.QueryRow(ctx, selectProducts+` WHERE p.slug = $1`, slug))
	if errors.Is(err, pgx.ErrNoRows) {
		return ProductRow{}, ErrNotFound
	}
	return row, err
}
