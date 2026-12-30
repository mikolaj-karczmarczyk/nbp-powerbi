#!/bin/bash
# Eksport danych z nbp.db do CSV dla Power BI (baza tylko do odczytu).
# Inna ścieżka do bazy: BAZA=/ścieżka/do/nbp.db bash eksport.sh
set -euo pipefail
BAZA="${BAZA:-$HOME/Projekty/nbp-mcp/data/nbp.db}"
WALUTY="'EUR','USD','GBP','CHF'"

if [ ! -f "$BAZA" ]; then
    echo "Błąd: nie ma bazy: $BAZA" >&2
    exit 1
fi
BAZA="$(cd "$(dirname "$BAZA")" && pwd)/$(basename "$BAZA")"
cd "$(dirname "$0")"
mkdir -p data
TYMCZASOWY="$(mktemp -d)"
trap 'rm -rf "$TYMCZASOWY"' EXIT

# Najpierw zapis do katalogu tymczasowego: błąd nie niszczy poprzednich plików.
eksportuj() {
    sqlite3 -readonly -csv "$BAZA" ".headers on" "$2" > "$TYMCZASOWY/$1.csv"
    if [ "$(wc -l < "$TYMCZASOWY/$1.csv")" -lt 2 ]; then
        echo "Błąd: brak danych dla $1. Czy baza jest załadowana?" >&2
        exit 1
    fi
}

eksportuj fact_mid_rate "
SELECT effective_date, currency_code, mid, prev_mid
FROM v_mid_rate
WHERE table_type = 'A' AND currency_code IN ($WALUTY)
ORDER BY effective_date, currency_code"

eksportuj dim_currency "
SELECT code AS currency_code, name AS currency_name
FROM dim_currency
WHERE code IN ($WALUTY)
ORDER BY code"

eksportuj dim_date "
SELECT date, year, quarter, month, day_of_week, is_weekend
FROM dim_date
WHERE date >= '2002-01-01'
  AND date <= (SELECT substr(max(effective_date), 1, 4) || '-12-31'
               FROM dim_nbp_table WHERE table_type = 'A')
ORDER BY date"

mv "$TYMCZASOWY"/*.csv data/
wc -l data/*.csv
