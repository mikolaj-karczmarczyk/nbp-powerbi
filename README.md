# Ryzyko walutowe firmy – raport Power BI

**Ile polska firma może zyskać lub stracić na zmianie kursu EUR, USD, GBP i CHF?**

Interaktywny raport Power BI zbudowany na danych z mojego projektu [nbp-mcp](https://github.com/mikolaj-karczmarczyk/nbp-mcp). Projekt jest **nieoficjalny**, niezależny, niezwiązany z NBP (Narodowy Bank Polski) i przez NBP niepopierany.

> **In English:** An **unofficial** Power BI report on the currency risk of a Polish company trading in EUR, USD, GBP and CHF. It shows how exchange rates changed, how volatile they were, and how much a given change would earn or cost an exporter or an importer. The data comes from my other project, [nbp-mcp](https://github.com/mikolaj-karczmarczyk/nbp-mcp), which loads the history of exchange rates published by NBP (the National Bank of Poland) into a local SQLite database. The project is independent, not affiliated with NBP and not endorsed by NBP. The report and the documentation below are in Polish.

![Strona Przegląd: kurs EUR i zmiana czterech walut w latach 2020–2026](obrazy/1-przeglad.png)

## Najważniejszy wniosek

**Waluta, która najbardziej zdrożała, nie była najbardziej zmienna.** W latach 2020–2026 najmocniej wzrósł kurs franka, ale najmocniej wahał się kurs dolara. Sama zmiana kursu nie mówi więc, jak trudno było przewidzieć koszt.

| Waluta | Zmiana kursu | Zmienność roczna |
|---|---|---|
| CHF | **22,89%** | 8,31% |
| USD | 10,12% | **10,39%** |
| GBP | 6,34% | 8,02% |
| EUR | 4,19% | 5,77% |

Zmiana: od ostatniego kursu z 2019 r. do 30.12.2026. Zmienność: odchylenie standardowe dziennych zmian kursu × √252.

Wniosek zależy od okresu. Jest taki sam dla lat 2003–2026, 2015–2026 i 2022–2026, ale nie dla samego 2026 r.: wtedy dolar zdrożał najbardziej (16,12%) i był też najbardziej zmienny (7,88%). Zmienność to jedna z miar ryzyka. O ryzyku firmy decyduje także wielkość i termin jej ekspozycji.

## Połączenie z nbp-mcp

Te dwa projekty tworzą jedną całość: **nbp-mcp zbiera i porządkuje dane, a ten raport zamienia je w odpowiedź na pytanie biznesowe.**

```mermaid
flowchart LR
    subgraph A[nbp-mcp]
        API[API NBP] --> L[loader] --> DB[(SQLite nbp.db)]
    end
    subgraph B[ten projekt]
        E[eksport.sh] --> CSV[3 pliki CSV] --> PQ[Power Query] --> M[model i miary DAX] --> R[raport]
    end
    DB --> E
```

- **Dane:** kursy zostały wyeksportowane z bazy nbp-mcp skryptem `eksport.sh`, który otwiera ją tylko do odczytu.
- **Struktura:** nazwy i podział na tabele `dim_` i `fact_` pochodzą z nbp-mcp. Dzięki temu w Power BI powstał schemat gwiazdy.
- **Poprzedni kurs:** kolumna `prev_mid` jest liczona w widoku `v_mid_rate` w nbp-mcp, a raport korzysta z gotowej wartości.
- **Kontrola:** najważniejsze wyniki miar porównano z zapytaniami SQL do tej samej bazy, które Claude wykonał narzędziem `query_sql` z nbp-mcp.

## Strony raportu

### 1. Przegląd: co stało się z kursami?

Kurs wybranej waluty w czasie, kurs początkowy i ostatni oraz porównanie zmiany czterech walut. Czytelnik wybiera walutę i okres.

### 2. Ryzyko: jak mocno wahały się kursy i kiedy zmieniały się najbardziej?

Zmienność roczna, największy dzienny spadek i wzrost oraz macierz zmian miesiąc po miesiącu.

![Strona Ryzyko: zmienność i macierz zmian miesięcznych](obrazy/2-ryzyko.png)

### 3. Kalkulator: ile to kosztuje firmę?

Czytelnik wybiera walutę, kwotę netto (różnica między należnościami a zobowiązaniami w tej walucie), zmianę kursu oraz kierunek: eksporter lub importer. Ten sam spadek kursu dla jednego oznacza stratę, a dla drugiego zysk.

Przykład: przy ekspozycji 100 000 EUR i spadku kursu o 5% wartość należności eksportera maleje o 22 184 PLN, a importer płaci o tyle mniej.

**Czy 5% to dużo?** Karta „Typowe wahanie w 3 mies.” pozwala to ocenić. To zmienność od 2020 r. przeliczona na 3 miesiące (63 notowania):

| Waluta | Typowe wahanie w 3 mies. | Spadek o co najmniej 5% | Wzrost o co najmniej 5% |
|---|---|---|---|
| EUR | ±2,89% | 2,7% | 2,8% |
| GBP | ±4,01% | 3,1% | 3,6% |
| CHF | ±4,16% | 4,3% | 10,3% |
| USD | ±5,19% | 14,8% | 18,0% |

Typowe wahanie jest w raporcie. Dwie ostatnie kolumny to odsetek 3-miesięcznych okresów z taką zmianą: spadek szkodzi eksporterowi, a wzrost importerowi. Policzono je zapytaniem SQL w nbp-mcp, dla nakładających się okresów kończących się od 2020 r.

Zmiana kursu mieściła się w granicach typowego wahania w 69% (USD) do 87% (GBP) takich okresów.

![Strona Kalkulator: wynik w złotych dla wybranego scenariusza](obrazy/3-kalkulator.png)

## Model danych

```text
dim_currency  1 ──→ *  fact_mid_rate  * ←── 1  dim_date
```

| Tabela | Zawartość |
|---|---|
| `fact_mid_rate` | kurs średni i poprzedni kurs, jeden wiersz na walutę i dzień notowania (25 256 wierszy) |
| `dim_currency` | cztery waluty: kod i nazwa |
| `dim_date` | ciągły kalendarz 2002–2026, oznaczony jako tabela dat |

Tabele `Kwota`, `Zmiana kursu` i `Kierunek` zawierają wybory użytkownika w kalkulatorze. Celowo nie mają relacji z resztą modelu.

## Przykładowe miary DAX

DAX to język formuł Power BI. Raport ma 14 miar, a trzy z nich pokazują najważniejsze obliczenia:

- **Kurs początkowy** szuka ostatniego kursu sprzed wybranego okresu, więc musi wyjść poza filtr dat.
- **Zmienność roczna** liczy odchylenie standardowe dziennych zmian kursu i przelicza je na rok.
- **Typowe wahanie w 3 mies.** używa poprzedniej miary, ale zawsze dla danych od 2020 r.

```dax
Kurs początkowy =
VAR PierwszyDzien = MIN(dim_date[date])
VAR DataOdniesienia =
    CALCULATE(
        MAX(fact_mid_rate[effective_date]),
        REMOVEFILTERS(dim_date),
        dim_date[date] < PierwszyDzien
    )
RETURN
    IF(
        HASONEVALUE(dim_currency[currency_code]),
        CALCULATE(
            AVERAGE(fact_mid_rate[mid]),
            REMOVEFILTERS(dim_date),
            dim_date[date] = DataOdniesienia
        )
    )

Zmienność roczna =
VAR OdchylenieDzienne =
    STDEVX.S(
        fact_mid_rate,
        DIVIDE(
            fact_mid_rate[mid] - fact_mid_rate[prev_mid],
            fact_mid_rate[prev_mid]
        )
    )
RETURN
    IF(
        HASONEVALUE(dim_currency[currency_code]),
        OdchylenieDzienne * SQRT(252)
    )

Typowe wahanie w 3 mies. =
CALCULATE(
    [Zmienność roczna],
    REMOVEFILTERS(dim_date),
    dim_date[year] >= 2020
)
    * SQRT(63 / 252)
```

## Najważniejsze decyzje i powody

| Decyzja | Powód |
|---|---|
| Kursów się nie sumuje | automatyczne sumowanie jest wyłączone, a każde obliczenie ma własną miarę |
| Kurs początkowy to ostatni kurs sprzed okresu | zmiana obejmuje wtedy cały okres, od pierwszego dnia |
| Bez wyboru jednej waluty karty kursów są puste | średnia z kursów różnych walut nic nie znaczy |
| Neutralne kolory zamiast czerwonego i zielonego | spadek kursu szkodzi eksporterowi, a pomaga importerowi |
| Kalkulator nie zależy od wybranego okresu | zawsze liczy od najnowszego kursu |
| Kliknięcie wykresu nie filtruje reszty strony | inaczej mogłoby bez ostrzeżenia zmienić wynik kalkulatora |
| Okres zaczyna się od 2003 r. | dla 2002 r. nie ma wcześniejszego kursu do porównania |
| Data danych w przypisie jest miarą | po odświeżeniu zmienia się sama |

## Jak otworzyć raport

1. Pobierz `ryzyko-walutowe.pbix`.
2. Otwórz go w Power BI Desktop (Windows). Dane są zapisane w pliku, więc nic więcej nie jest potrzebne.

Raport zapisano ostatnio w wydaniu z grudnia 2026. Starsza wersja programu może wymagać aktualizacji.

## Jak odświeżyć dane

1. W projekcie [nbp-mcp](https://github.com/mikolaj-karczmarczyk/nbp-mcp) pobierz nowe kursy: `uv run python -m nbp_mcp.ladowanie`. Jeśli nie masz jeszcze bazy, najpierw przejdź instrukcję z README nbp-mcp i załaduj całą historię.
2. Uruchom `bash eksport.sh`. Skrypt szuka bazy w `~/Projekty/nbp-mcp/data/nbp.db`. Inną ścieżkę podasz tak: `BAZA=/ścieżka/do/nbp.db bash eksport.sh`.
3. Skopiuj folder `data` do `C:\Projekty\nbp-powerbi\` na komputerze z Power BI. Inne miejsce wymaga zmiany źródła danych w raporcie.
4. W Power BI Desktop kliknij **Odśwież**.

Skrypt wymaga programu `sqlite3` i był uruchamiany tylko na macOS. Folder `data` powstaje po jego uruchomieniu i nie ma go w repozytorium.

## Ograniczenia

- Kurs średni NBP nie jest kursem, po którym firma kupi lub sprzeda walutę.
- Raport pokazuje dane historyczne i scenariusze. Nie jest prognozą ani rekomendacją zabezpieczenia.
- „Zysk” i „strata” to różnica wartości w PLN względem ostatniego kursu średniego, a nie wynik księgowy ani różnica względem kursu z umowy lub faktury.
- Kwotę netto podaje użytkownik. Kalkulator sam nie uwzględnia kosztów w tej samej walucie, istniejących zabezpieczeń, podatków ani terminów płatności.
- Suwak od −30% do 30% pokazuje scenariusze, a nie ich prawdopodobieństwo. Typowe wahanie opisuje przeszłość i nie jest granicą możliwej zmiany.
- Oś wykresu kursu nie zaczyna się od zera, co wizualnie powiększa wahania.

## Źródło danych

Źródło: nbp.pl ([API NBP](https://api.nbp.pl/)), kursy średnie z tabeli A. Aktualizacja danych na dzień 30.12.2026, dane pobrano 30.12.2026. Zakres: od 2002-01-02.

**Co projekt przetwarza.** Kursy są takie, jak podaje NBP. Od projektu pochodzą zmiany procentowe, zmienność, wyniki kalkulatora i pozostałe obliczenia.

NBP nie odpowiada za działanie tego projektu ani za jego wyniki.

## Jak powstał

Autor: Mikołaj Karczmarczyk

Formuły i skrypt powstały z pomocą Claude. Raport w Power BI zbudowałem własnoręcznie.

## Licencja

[MIT](LICENSE), © 2026 Mikołaj Karczmarczyk. Licencja dotyczy raportu, miar DAX i skryptu, a nie danych NBP, także tych zapisanych w pliku `.pbix`.
