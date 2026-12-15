# Beyond the Dose — GLP-1 Market & Drug Safety Analytics

> An end-to-end **Medallion Architecture (Bronze → Silver → Gold)** data warehouse built on SQL Server, turning five source files from four public data sources into a governed **Galaxy (fact constellation) schema**, analysed through a **6-page Power BI report** with a full DAX measure layer and a matching **6-page Excel dashboard** built on the same cleaned data.

![SQL Server](https://img.shields.io/badge/SQL%20Server-Data%20Warehouse-red)
![T-SQL](https://img.shields.io/badge/T--SQL-ETL-blue)
![Power%20BI](https://img.shields.io/badge/Power%20BI-Dashboard-yellow)
![DAX](https://img.shields.io/badge/DAX-Measures-green)
![Excel](https://img.shields.io/badge/Excel-Pivot%20Dashboard-217346)
![Status](https://img.shields.io/badge/Status-Graduation%20Project-informational)

---

## 📌 Table of Contents

- [Overview](#-overview)
- [Architecture](#-architecture)
- [Tech Stack](#-tech-stack)
- [Pipeline & Execution Order](#-pipeline--execution-order)
- [Repository Structure](#-repository-structure)
- [Installation & Setup](#-installation--setup)
- [Data Dictionary](#-data-dictionary)
- [DAX Measure Layer](#-dax-measure-layer)
- [Power BI Dashboard](#-power-bi-dashboard)
- [Excel Dashboard](#-excel-dashboard)
- [Dashboard Preview](#dashboard-preview)
- [Excel Dashboard Preview](#excel-dashboard-preview)
- [Key Insights](#-key-insights)
- [Data Validation](#-data-validation)
- [Known Limitations](#-known-limitations)
- [Roadmap](#-roadmap)
- [Contributors](#-contributors)
- [License](#-license)

---

## 📊 Overview

GLP-1 receptor agonists moved from diabetes treatment to one of the fastest growing categories in pharma. Public discussion, clinical research and stock prices all moved with it, but the data behind each of those lives in a different place and a different shape.

This project brings five source files (four public data sources plus a drug reference table) into a single governed warehouse and answers four questions:

1. **Safety** — which adverse events are reported, how serious are they, and how has reporting changed over time?
2. **Research** — how much clinical research sits behind these drugs, and how do the two market leaders compare?
3. **Demand** — is public interest growing, and where is it coming from?
4. **Market** — does the stock market price this growth in?

### Business Questions

The dashboards are built to answer these ten questions:

1. What are the top 10 reported adverse reactions for each drug?
2. Which drugs have the highest serious, death and hospitalization rates?
3. How did unique report counts change from 2012 to 2025, and does it relate to drug launches?
4. How are reports distributed by age and sex, and does the serious rate differ between groups?
5. Which countries report the most, and what share of reports have an unknown country?
6. How are clinical trials distributed by phase and status, and which sponsor (Novo Nordisk or Eli Lilly) has more trials?
7. Which investigational drugs (orforglipron, retatrutide, etc.) are in which phase, and how many participants are enrolled?
8. How did LLY and NVO perform since 2017, and which stock returned more?
9. Did search interest (Ozempic, Mounjaro...) rise alongside stock moves or after FDA approval dates?
10. In which regions (US, GB, IN, PK, SA, AE) is interest in each term highest?

### Key Facts

| Item | Details |
|---|---|
| Source datasets | **5 CSV files** (FAERS, ClinicalTrials.gov, Google Trends, stock prices, drug overview) |
| Largest table | `adverse_events` — **149,209 rows** (54,170 distinct reports) |
| Architecture | **Medallion: Bronze → Silver → Gold** |
| Database | Microsoft SQL Server (`GLP1_DW`) |
| ETL | T-SQL |
| Reporting | **Power BI** (6 pages + drill-through) and **Excel** (6 pivot-driven pages) |
| Gold layer | **4 fact views + 10 dimension views** |
| Model | **Galaxy schema**: 4 facts sharing conformed dimensions, 19 one-to-many relationships (18 active, 1 inactive), single filter direction |
| Period | Dashboards cover 2012–2026. Adverse events run 2012–2025 (data ends 17 Jan 2025); stocks and search trends run to April 2026 |

### Source Datasets

| File | Rows | Content |
|---|---:|---|
| `adverse_events.csv` | 149,209 | FDA adverse event case reports: drug, reaction, patient sex and age, country, seriousness flags |
| `stock_prices.csv` | 4,680 | Daily prices and volume for LLY and NVO |
| `search_trends.csv` | 3,500 | Google Trends interest by term, country and month |
| `clinical_trials.csv` | 1,953 | Trial records: status, phase, sponsor, condition, enrollment |
| `drugs_overview.csv` | 10 | Reference table of the drugs in scope (generic name, brands, manufacturer, indication, approval date) |

### Medallion Architecture

| Layer | Description |
|---|---|
| 🥉 **Bronze** | Raw, unmodified copy of every CSV. No casting, no cleaning (all columns are text). One table per source file. |
| 🥈 **Silver** | Cleaned, standardised and type-cast tables. Applies the same cleaning rules as the Power Query workflow in Excel, so results match across Excel, SQL and Power BI. No rows are removed. Primary keys and CHECK constraints protect the data. **No joins.** |
| 🥇 **Gold** | Business-ready SQL views built directly on Silver: 4 fact views and 10 dimension views, consumed by Power BI. **All joins live here.** |

> **Implementation note:** Gold is implemented as **views**, not physical tables. The cleaning logic stays in one place, no data is duplicated, and Power BI always reads the current state of Silver.

---

# 🏗️ Architecture

```mermaid
flowchart LR
    A[📄 5 CSV sources] --> B[🥉 Bronze<br/>raw tables<br/>no transformation]
    B --> C[🥈 Silver<br/>cleaned & typed tables<br/>same rules as Power Query]
    C --> D[🥇 Gold<br/>4 fact views + 10 dimension views]
    D --> E[📊 Power BI<br/>6 pages + drill-through]
    D --> G[📗 Excel dashboard<br/>6 pages, pivots + slicers]
    D --> F[🔎 Ad-hoc SQL<br/>validation queries]
```

## Galaxy Schema

Four fact views, each with its own grain, share conformed dimensions. Solid arrows are active relationships; the dotted arrow is the inactive relationship used with `USERELATIONSHIP`.

```mermaid
flowchart LR
    subgraph SHARED[Shared dimensions]
        DD[v_dim_date]
        DR[v_dim_drug]
        DCO[v_dim_country]
        DB[v_dim_brand]
        DCM[v_dim_company]
    end
    subgraph OWN[Fact-specific dimensions]
        DP[v_dim_patient]
        DRE[v_dim_reaction]
        DO[v_dim_outcome]
        DPH[v_dim_phase]
        DS[v_dim_trial_status]
    end

    FA[v_fact_adverse_event]
    FT[v_fact_clinical_trial]
    FS[v_fact_search_interest]
    FP[v_fact_stock_price]

    DD --> FA
    DD --> FT
    DD -. completion_date .-> FT
    DD --> FS
    DD --> FP
    DR --> FA
    DR --> FT
    DR --> FS
    DCO --> FA
    DCO --> FS
    DB --> FA
    DB --> FS
    DCM --> FT
    DCM --> FP
    DP --> FA
    DRE --> FA
    DO --> FA
    DPH --> FT
    DS --> FT
```

### Modeling Notes

- **4 fact views and 10 dimension views**; 19 relationships in the Power BI model (18 active, 1 inactive).
- Every relationship is **one-to-many**, from the dimension to the fact table, on **natural keys** (for example `country_code`, `generic_name`, `brand_name`). Fact views hold keys and measures only.
- Filter direction is **single**, dimension to fact, so slicers propagate correctly and measures cannot contradict each other. No bidirectional relationships are used.
- `v_dim_date` drives all time-based filtering. The trial fact has two dates: `start_date` is the active relationship and `completion_date` is inactive (used in measures with `USERELATIONSHIP`).
- Shared dimensions: date (all 4 facts), drug (adverse events, trials, search), country and brand (adverse events, search), company (trials, stocks).
- Class-level members (`General (GLP-1)` in the drug dimension, `GLP-1` in the brand dimension) keep the search term `GLP-1` from creating orphan rows.
- Trial conditions use flag columns (`t1d`, `t2d`, `obesity_overweight`, `healthy`) in the trial fact, the same logic as the Excel workbook. There is no bridge table.

---

# 🛠️ Tech Stack

| Technology | Role | Why It Was Chosen |
|---|---|---|
| **Microsoft SQL Server** | Hosts Bronze, Silver and Gold schemas | Native schema separation, fast bulk loads, strong T-SQL window and aggregation functions |
| **SSMS** | Development and execution | T-SQL authoring, profiling and validation queries |
| **T-SQL** | Cleaning and modelling logic | Keeps transformation close to the data and reproducible |
| **Power Query (Excel)** | Reference cleaning | Its M code was converted step by step into T-SQL so both produce the same numbers |
| **Power BI Desktop** | Semantic model, DAX and report | Dimensional modelling, filter context, interactive slicers |
| **Microsoft Excel** | Second dashboard, built on the same source files | PivotTables, calculated KPIs, slicers and linked charts — the fastest way to hand the analysis to a non-technical audience |
| **CSV** | Source format | Mirrors how real public data is published |
| **GitHub** | Version control and delivery | One source of truth for scripts, dashboard screenshots and documentation |

---

# ⚙️ Pipeline & Execution Order

Five SQL scripts, run in order. Every script drops and recreates its own objects, so the whole pipeline can be re-run from the start.

| Step | Script | Purpose | Objects Created |
|---:|---|---|---|
| 1 | `00_initialize_database.sql` | Create the database and the three schemas | `GLP1_DW`, `bronze`, `silver`, `gold` |
| 2 | `01a_bronze_load.sql` | Create the raw tables, load the CSVs as-is, check row and column counts | 5 Bronze tables |
| 3 | `01b_bronze_profiling.sql` | 53 read-only data-quality checks on the raw data | Query results only |
| 4 | `02_silver_transformation.sql` | Clean, type-cast and standardise (same rules as Power Query), then validate against the cleaned Excel files | 6 Silver tables, `silver.fn_round_half_even` |
| 5 | `03_gold.sql` | Build the analytical views and validate the model | 10 dimension views + 4 fact views |

> ⚠️ The Bronze load uses a hard-coded local file path. Update it to your own machine before running the project.

### Silver Cleaning Rules

- **Same rules as Power Query.** The M code from the Excel workbooks was extracted and rebuilt in T-SQL. Silver reads the raw Bronze tables, never the cleaned Excel files.
- **No rows removed**, no joins. Missing values and outliers are kept on purpose (see [Known Limitations](#-known-limitations)).
- **Rounding:** Power Query rounds half to even (40.5 becomes 40, 37.5 becomes 38) while T-SQL `ROUND` rounds half up. `silver.fn_round_half_even` reproduces Power Query for patient ages (to integers) and stock prices (to 2 decimals). Without it 617 ages and 80 prices would differ.
- **Adverse events:** `age_group` (`Unknown`, `0-18`, `19-44`, `45-64`, `above 64`), seriousness flags as bits, country trimmed and cleaned.
- **Clinical trials:** status and phase standardised (blank and `NA` phase become `Not Applicable`), HTML entities fixed, `duration_months`, `enrollment_category` (up to 50 Small, up to 300 Medium, above 300 Large), condition flags, `sponsor_group`.
- **Search trends:** `generic_name` derived from the term (Ozempic and Wegovy → semaglutide, Mounjaro and Zepbound → tirzepatide, other terms → `General (GLP-1)`).
- **Stock prices:** prices rounded, `daily_change`, `market_status`, `total_traded_value`, English month names, company name standardised.
- **Drugs:** blank brand names become `Not Marketed`.

---

# 📁 Repository Structure

```text
project root/
│
├── README.md
│
├── data/
│   ├── adverse_events.csv
│   ├── clinical_trials.csv
│   ├── search_trends.csv
│   ├── stock_prices.csv
│   └── drugs_overview.csv
│
├── sql/
│   ├── 00_initialize_database.sql
│   ├── 01a_bronze_load.sql
│   ├── 01b_bronze_profiling.sql
│   ├── 02_silver_transformation.sql
│   └── 03_gold.sql
│
├── power bi/
│   ├── GLP1_Analysis.pbix
│   ├── model_galaxy_schema.png
│   ├── 01_home.jpg
│   ├── 02_adverse_events.jpg
│   ├── 03_drug_safety.jpg
│   ├── 04_clinical_trials.jpg
│   ├── 05_stock_performance.jpg
│   ├── 06_search_trends.jpg
│   └── 07_drill_through.jpg
│
├── excel/
│   ├── GLP1_Dashboard.xlsx
│   ├── 01_overview.jpg
│   ├── 02_drug_safety.jpg
│   ├── 03_clinical_reports.jpg
│   ├── 04_patients_countries.jpg
│   ├── 05_market_search.jpg
│   └── 06_market_trial_activity.jpg
│
└── docs/
    ├── sql_documentation.pdf
    └── presentation.pdf
```

| Folder | Purpose |
|---|---|
| `data/` | Raw source files |
| `sql/` | All T-SQL scripts in required execution order |
| `power bi/` | `.pbix` file, model screenshot and dashboard page exports |
| `excel/` | Excel workbook and the six page exports of the Excel dashboard |
| `docs/` | SQL documentation and presentation material |

---

# 🚀 Installation & Setup

## Prerequisites

- Microsoft SQL Server (Developer or Express is enough for this volume)
- SQL Server Management Studio
- Power BI Desktop

## 1. Clone the Repository

```bash
git clone https://github.com/<your-username>/<your-repo>.git
```

## 2. Set the Bronze File Path

Open `sql/01a_bronze_load.sql` and update each `BULK INSERT ... FROM` path to your local copy of the CSVs in `data/`. The files use Windows line endings (CRLF), so the row terminator is `0x0d0a`.

```sql
BULK INSERT bronze.adverse_events
FROM 'C:\path\to\your\adverse_events.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0d0a',
    CODEPAGE = '65001',
    TABLOCK
);
```

## 3. Run the Scripts in Order

```text
00_initialize_database.sql
        ↓
01a_bronze_load.sql
        ↓
01b_bronze_profiling.sql
        ↓
02_silver_transformation.sql
        ↓
03_gold.sql
```

Check the validation result sets at the end of `01a`, `02` and `03` before moving on. Every status column must show `OK` and every orphan or duplicate count must be 0.

## 4. Open the Power BI Report

Open `power bi/GLP1_Analysis.pbix`, then:

1. **Transform Data → Data Source Settings**
2. Point the connection to your server, database `GLP1_DW` and the `gold` schema
3. Refresh

The SQL Server service must be running for a refresh. Without a refresh the report works from the data stored in the `.pbix`.

---

# 📖 Data Dictionary

The Gold layer exposes **4 fact views** and **10 dimension views**. Gold uses natural keys, so each fact view holds keys, attributes and measures only.

## Fact views

### `gold.v_fact_adverse_event`

Grain: one row per report and reaction (149,209 rows, 54,170 distinct reports).

| Column | Description |
|---|---|
| `safetyreportid` | Case report identifier (repeats when a report has several reactions) |
| `receive_date` | Date the report was received |
| `generic_name`, `brand_name` | Drug (keys to `v_dim_drug` and `v_dim_brand`) |
| `country_code` | Reporting country (key to `v_dim_country`) |
| `patient_key` | Patient sex and age group (key to `v_dim_patient`) |
| `reaction`, `outcome` | Reported reaction term and its outcome |
| `patient_age`, `patient_age_unit`, `patient_weight_kg` | Patient attributes |
| `serious` | Serious case flag (report level) |
| `seriousness_hospitalization` | Hospitalisation flag (report level) |
| `seriousness_death` | Death flag (report level) |
| `seriousness_disabling` | Disabling flag (report level) |
| `seriousness_lifethreatening` | Life-threatening flag (report level) |
| `is_fatal_outcome` | 1 when the reaction outcome is Fatal (reaction level) |

> The seriousness flags repeat on every row of a report, so counts and rates use `DISTINCTCOUNT(safetyreportid)`. `seriousness_death` (5,669 rows) and `is_fatal_outcome` (1,580 rows) are different measures.

### `gold.v_fact_clinical_trial`

Grain: one row per trial (1,953 rows).

| Column | Description |
|---|---|
| `nct_id` | Trial identifier |
| `start_date`, `completion_date` | Trial dates (two relationships to `v_dim_date`, one inactive) |
| `generic_name` | Drug queried |
| `company_name` | Sponsor group: Eli Lilly, Novo Nordisk or Other |
| `phase`, `overall_status`, `study_type` | Trial classification |
| `brief_title`, `lead_sponsor`, `conditions` | Descriptive text |
| `enrollment`, `enrollment_category`, `zero_enrollment_flag` | Participants and size class |
| `duration_months`, `is_completed`, `start_year` | Duration and completion |
| `t1d`, `t2d`, `obesity_overweight`, `healthy`, `total_condition` | Condition flags and how many of the four matched |

### `gold.v_fact_search_interest`

Grain: one row per term, country or region, and month (3,500 rows).

| Column | Description |
|---|---|
| `search_date` | First day of the month |
| `country_code` | Country or region (key to `v_dim_country`; `WORLD` is a region) |
| `generic_name`, `brand_name`, `term` | Drug and search term |
| `search_interest` | Relative search interest index (0 to 100) |

### `gold.v_fact_stock_price`

Grain: one row per ticker and trading day (4,680 rows).

| Column | Description |
|---|---|
| `ticker` | `LLY` or `NVO` |
| `company_name` | Standardised company name (key to `v_dim_company`) |
| `trade_date` | Trading date |
| `open`, `high`, `low`, `close`, `adj_close` | Prices rounded to 2 decimals |
| `volume` | Traded volume |
| `daily_change`, `market_status`, `total_traded_value` | Close minus open, Bullish / Bearish / Flat, close times volume |

## Dimension views

| View | Key | Rows | Notes |
|---|---|---:|---|
| `gold.v_dim_date` | `full_date` | 5,479 in Power BI | The SQL view generates 2000 to 2050; the Power BI model keeps 2012 to 2026 |
| `gold.v_dim_country` | `country_code` | 75 | `country_name` and `geo_type`; `WORLD` has type Region |
| `gold.v_dim_drug` | `generic_name` | 11 | Includes `drug_status`, manufacturer, indication flags and the class-level member `General (GLP-1)` |
| `gold.v_dim_brand` | `brand_name` | 13 | One row per brand, plus the class-level member `GLP-1` |
| `gold.v_dim_company` | `company_name` | 6 | Eli Lilly, Novo Nordisk, AstraZeneca, Sanofi, GSK, Other; `ticker` where stock data exists |
| `gold.v_dim_patient` | `patient_key` | 15 | Sex and age group, with `age_group_order` |
| `gold.v_dim_reaction` | `reaction` | 4,604 | Unique reaction terms |
| `gold.v_dim_outcome` | `outcome` | 6 | With `outcome_order` |
| `gold.v_dim_phase` | `phase` | 8 | With `phase_order` |
| `gold.v_dim_trial_status` | `overall_status` | 9 | Trial status |

Columns that were in the Excel workbooks and now come from a dimension: `Country_name` and `Geo_type` (`v_dim_country`), `Year` and `Month Name` (`v_dim_date`).

---

# 🧮 DAX Measure Layer

Every KPI is a **measure**, not a calculated column, so it responds to the filter context of the page instead of being fixed at refresh time.

| Pattern | Function | Used For |
|---|---|---|
| Distinct counting | `DISTINCTCOUNT` | Total Reports, Total Trials |
| Row counting | `COUNTROWS` | Total Reactions |
| Conditional counting | `CALCULATE` with a flag filter | Serious, Hospitalisation, Death, Disabling, Life-Threatening |
| Safe ratios | `DIVIDE` | Every % measure |
| Multi-step logic | `VAR` | Stock Performance Index, Annual Return %, Top Term, Top Country |
| Filter removal | `REMOVEFILTERS` | First and last trading date inside the selected period |
| Top-N text | `TOPN` + `CONCATENATEX` | Most Popular Search Term, Highest Interest Country |

Example:

```dax
Serious Reports =
CALCULATE (
    DISTINCTCOUNT ( 'v_fact_adverse_event'[safetyreportid] ),
    'v_fact_adverse_event'[serious] = TRUE ()
)

Serious Reports% =
DIVIDE ( [Serious Reports], [Total Reports] )
```

Base measures such as `[Total Reports]` and `[Total Trials]` are reused inside the ratio and conditional measures, so a change in one place updates the whole report.

---

# 📊 Power BI Dashboard

| Page | Question it answers |
|---|---|
| **1. Home Page** | What does the whole market look like in one screen? |
| **2. Adverse Events** | Which reactions repeat, how have they changed, and which drug causes which |
| **3. Drug Safety & Demographic** | How serious are the reports, where do they come from, and who do they affect |
| **4. Clinical Trials** | How much research exists, in which phase, sponsored by whom |
| **5. Stock Performance** | How did LLY and NVO perform, in price and annual return |
| **6. Search Trends & Market Interest** | Is public interest growing, and does it relate to stock return |
| **7. Drug Details (drill-through)** | Full metrics for one selected drug |

## Dashboard Preview

### 1. Home Page
![Home Page](Power%20BI/Dashboard%201.PNG)

### 2. Adverse Events Analysis
![Adverse Events](Power%20BI/Dashboard%202.PNG)

### 3. Drug Safety & Demographic
![Drug Safety](Power%20BI/Dashboard%203.PNG)

### 4. Clinical Trials Analysis
![Clinical Trials](Power%20BI/Dashboard%204.PNG)

### 5. Stock Performance (LLY vs NVO)
![Stock Performance](Power%20BI/Dashboard%205.PNG)

### 6. Search Trends & Market Interest
![Search Trends](Power%20BI/Dashboard%206.PNG)

### Drill Through
![Drill Through](Power%20BI/Drill%20Through.PNG)

### Data Model
![Data Model](Power%20BI/Model.PNG)
---

# 📗 Excel Dashboard

The same analysis rebuilt in **Microsoft Excel**, on the same five source files, for anyone who needs the numbers without opening Power BI. Six pages, all driven by PivotTables, slicers and calculated KPIs.

| Page | What it answers | Headline numbers |
|---|---|---|
| **1. Overview** | How big is the dataset and how has reporting moved since 2012 | 54,170 reports · 1,953 trials · 34.6M enrolled |
| **2. Drug Safety** | How serious are the reports and which reactions dominate | Serious 28.6% · Death 2.4% · Hospitalisation 11.0% |
| **3. Clinical Reports** | How much research exists and who runs it | Novo Nordisk 388 trials · Eli Lilly 207 · Other 1,358 |
| **4. Patients & Countries** | Who is being reported and where | Female 63.4% · Male 30.6% · Unknown country 3.4% |
| **5. Market & Search** | Is public interest moving with the stock | LLY total return 1,272% · NVO 186% |
| **6. Market Performance & Trial Activity** | Return, market state, trial phase and disease focus in one view | Phase 3 leads with 464 trials · 1,172 completed |

### Workbook Structure

| Sheet group | Contents |
|---|---|
| Source sheets | `AE-Raw`, `clinical_trials1`, `search_trends`, `stock_prices`, `drugs_overview` — the five CSVs loaded as-is |
| Prepared tables | `clinical_final`, `Report_Clinical` — cleaned clinical table and its reporting view |
| KPI layer | `KPI calc` — distinct reports, serious rate, death rate, hospitalisation rate, enrollment, drug and trial counts |
| Page builds | `Overview D1`, `Patients & Countries D2`, `Clinical Reports D3`, `Drug Safety(1)`, `Market&Status(2)` |
| Pivot sources | `Top countries in reports(5)`, `Top 10 reactions(1)`, `Report count 2012-2025(3)`, `Distripution by age and sex(4)`, `trial phase (6)`, `sponser trials(6)`, `trial status (6)` |
| Slicer helpers | `Dim_Country`, `dates reports`, `dates stocks`, `dates trends` — the country and date lists that feed the slicers |

### How the two dashboards relate

- Both read the **same five CSVs**. No new source, no new definition of a report or a trial.
- Power BI works from the **Gold views**; Excel works from the **flat source sheets** and does the aggregation with PivotTables.
- The KPI layer in `KPI calc` mirrors the DAX measures one for one, so the same question gives the same answer in either tool. The drill-through totals in Power BI (149,209 reactions, 4,604 unique reactions, 1,953 trials, 34,596,483 enrolled) match the SQL results.

### Excel Dashboard Preview

#### 1. Overview
![Excel Overview](excel/01_overview.jpg)

#### 2. Drug Safety
![Excel Drug Safety](excel/02_drug_safety.jpg)

#### 3. Clinical Reports
![Excel Clinical Reports](excel/03_clinical_reports.jpg)

#### 4. Patients & Countries
![Excel Patients and Countries](excel/04_patients_countries.jpg)

#### 5. Market & Search
![Excel Market and Search](excel/05_market_search.jpg)

#### 6. Market Performance & Trial Activity
![Excel Market Performance](excel/06_market_trial_activity.jpg)

---

# 🔍 Key Insights

- **54K case reports contain 149K reactions and 5K unique reactions.** One report can carry several reactions (about 2.75 on average), so report and reaction counts are not interchangeable.
- **28.6% of reports are serious** (16K), including **6K hospitalisations** (11.0%) and **1K deaths** (2.4%).
- **The most frequent reactions are gastrointestinal**: nausea (7.6K), vomiting (3.7K) and diarrhoea (3.2K), consistent with how GLP-1 drugs act on appetite and digestion. Next come blood glucose increased (3.4K) and administration problems such as incorrect dose (3.1K), injection site pain (3.0K) and device use error (2.7K).
- **Reporting is concentrated in the United States** (47K reports, 87.5%) and **63% of reports are for female patients**. About 43% of reports have no age (23,178 of 54,170) and 3.4% have an unknown country.
- **Research is substantial**: 2K trials with 35M enrolled participants, and 60% of the trials (1,172) are completed. **Novo Nordisk runs 388 trials against 207 for Eli Lilly.**
- **Eli Lilly outperformed Novo Nordisk in the market**: the performance index (base 100 at the start of 2017) reached 1,372 for Eli Lilly against 286 for Novo Nordisk at the latest date.
- **Public interest grew sharply from 2022**, with **Ozempic** as the top search term, Mounjaro overtaking it in the most recent period, and the **United States** as the top country.
- **Each drug has its own reaction signature**, which is the most useful page for a safety reader: albiglutide is dominated by **device use error** (2,699), tirzepatide by **incorrect dose administered** (2,538), semaglutide and liraglutide by **nausea** (2,471 and 1,594), and exenatide by **blood glucose increased** (1,307). Reading the class as one average would hide all four.
- **Enrollment is dominated by a few very large observational studies**: one trial alone enrolls 23.3M, and about 98% of all participants sit in studies with no assigned phase. Phase 3 has the most trials (464) but only about 1% of enrollment, so enrollment totals say little about the stage of the evidence.
- **The market priced the category very differently for the two leaders**: Eli Lilly returned **1,272%** over the period against **186%** for Novo Nordisk, while both sat **bullish** for about half the sessions.

---

# ✅ Data Validation

Validation is built into the scripts, so every run proves the result:

| Script | Checks |
|---|---|
| `01a_bronze_load.sql` | Loaded rows and column counts against the source files (149,209 / 10 / 1,953 / 3,500 / 4,680 rows) |
| `01b_bronze_profiling.sql` | 53 anomaly checks on the raw data: missing values, ranges, duplicates, multi-value cells, cross-table key matches |
| `02_silver_transformation.sql` | 50 metrics compared with the cleaned Excel workbooks (counts, sums, category totals), Bronze against Silver row counts, and join-key checks |
| `03_gold.sql` | 63 checks: 32 reconciliation metrics against Excel and Silver, 11 dimension key uniqueness checks, 20 orphan checks between facts and dimensions |

In Power BI the drill-through page totals match the SQL results. The three tools (Excel, SQL, Power BI) share one set of cleaning decisions, so any change to those decisions must be made in all three.

---

# ⚠️ Known Limitations

- **Adverse event reports are not proof of causation.** There is no control group of patients who took the drug without a reaction, and reporting rates vary by country. The report describes associations in reported data, not causal effects.
- **Reporting bias**: a country with a mandatory reporting system will always appear larger.
- **The adverse event extract looks capped.** Distinct reports per drug sit close to multiples of 5,000 (semaglutide 14,992, liraglutide 9,978, tirzepatide 9,969, exenatide 9,236, dulaglutide 4,994, albiglutide 4,982), and tirzepatide has 4,913 reports in 2022, 32 in 2023 and 4,933 in 2024. Treat per-drug volumes and yearly peaks as a sample, not as true incidence, and prefer rates to counts.
- **Partial years**: adverse events end on 17 January 2025 (only 36 reports in 2025), and stocks and search trends end in April 2026, so the last point of those series looks artificially low.
- **Search interest is relative**, not absolute volume. About 51% of the rows are zero, so the overall average (10.07) is low; compare terms and years instead.
- **Missing and unknown values are kept on purpose** so Excel, SQL and Power BI return identical numbers: age missing in 54,817 rows (43% of reports), country `UNK` in 6,038, sex unknown in 6,350, outcome unknown in 90,845, 16 weights above 300 kg, and one trial with 23.3M enrolled.
- **Trial dates are incomplete**: 637 trials have no start date, 772 no completion date, and 462 completed trials have no completion date. The Power BI date table covers 2012 to 2026, so 36 trials that started before 2012 and 197 that complete after 2026 do not match it when a date filter is applied.
- **Sponsor grouping**: trials from sponsors other than Eli Lilly and Novo Nordisk (including AstraZeneca, Sanofi and GSK) are grouped as `Other`, and only Eli Lilly (LLY) and Novo Nordisk (NVO) have stock data.
- **Condition flags overlap** (a trial can count as several) and 391 trials match none of the four conditions.
- **The death flag is report-level** while `is_fatal_outcome` is reaction-level; use distinct report counts for rates.
- The Bronze load uses a hard-coded local path and must be updated per machine.
- **`Dim_Country` and the date helper sheets in Excel are static lists**, not queries, so a new country or a new month in the source needs a manual refresh.

---

# 🗺️ Roadmap

- [ ] Re-pull the adverse event data without the per-query limit and compare the results
- [ ] Add SQL Server Agent scheduling for the full pipeline
- [ ] Add row-level security by country
- [ ] Extend the model with prescription and sales volume data
- [ ] Rebuild one dashboard page in Python (pandas + Streamlit) as a comparison
- [ ] Add automated data-quality tests with expected thresholds

---

# 👥 Contributors

DEPI (Digital Egypt Pioneers Initiative) graduation project.

| Name | Role |
|---|---|
| Hana Maher Yousef Mohamed | Designed and developed the interactive Power BI Dashboard |
| Mai Mohamed Mahmoud Lotfy | Performed data cleaning and transformation using Power Query and prepared Excel Reports |
| Rahma Hamdy Fathy Abdelaal | Worked on SQL queries and data exploration |
| Fatma Ramadan Ahmed Ali | Performed data cleaning using Power Query and designed interactive Excel Dashboard |
| Esraa Mohamed Salah Eldin Mohamedi | Created DAX measures and developed the data model |
| **Eng. Adel Youssef** | Mentor & Supervisor |

Contact: open an issue on this repository.

---

# 📄 License

Released for educational and portfolio purposes. Source data belongs to its original publishers (FDA FAERS, ClinicalTrials.gov, Google Trends, public stock data).
