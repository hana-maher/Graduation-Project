USE GLP1_DW;
GO
------0. Clean up
DROP VIEW IF EXISTS gold.v_fact_adverse_event;
DROP VIEW IF EXISTS gold.v_fact_clinical_trial;
DROP VIEW IF EXISTS gold.v_fact_search_interest;
DROP VIEW IF EXISTS gold.v_fact_stock_price;
DROP VIEW IF EXISTS gold.v_dim_trial_status;
DROP VIEW IF EXISTS gold.v_dim_phase;
DROP VIEW IF EXISTS gold.v_dim_outcome;
DROP VIEW IF EXISTS gold.v_dim_reaction;
DROP VIEW IF EXISTS gold.v_dim_patient;
DROP VIEW IF EXISTS gold.v_dim_company;
DROP VIEW IF EXISTS gold.v_dim_brand;
DROP VIEW IF EXISTS gold.v_dim_drug;
DROP VIEW IF EXISTS gold.v_dim_country;
DROP VIEW IF EXISTS gold.v_dim_date;
GO
------DIMENSIONS
------1)DDL - v_dim_date (calendar 2000-01-01 .. 2050-12-31, key = full_date)
CREATE VIEW gold.v_dim_date AS
WITH nums AS (
    SELECT TOP (DATEDIFF(DAY, '2000-01-01', '2050-12-31') + 1)
           ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
    FROM sys.all_objects a
    CROSS JOIN sys.all_objects b
),
d AS (
    SELECT DATEADD(DAY, n, CAST('2000-01-01' AS DATE)) AS full_date
    FROM nums
)
SELECT
    full_date,
    YEAR(full_date)                                                   AS [year],
    DATEPART(QUARTER, full_date)                                      AS quarter_number,
    CONCAT('Q', DATEPART(QUARTER, full_date))                         AS quarter_name,
    MONTH(full_date)                                                  AS month_number,
    CHOOSE(MONTH(full_date), 'January','February','March','April','May','June',
                             'July','August','September','October','November','December') AS month_name,
    YEAR(full_date) * 100 + MONTH(full_date)                          AS year_month_number,
    CONCAT(YEAR(full_date), '-', RIGHT('0' + CAST(MONTH(full_date) AS VARCHAR(2)), 2)) AS year_month,
    DAY(full_date)                                                    AS day_of_month,
    CHOOSE(DATEDIFF(DAY, '19000101', full_date) % 7 + 1,
           'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday') AS day_name,
    CASE WHEN DATEDIFF(DAY, '19000101', full_date) % 7 IN (5, 6) THEN 1 ELSE 0 END AS is_weekend
FROM d;
GO
------2)DDL - v_dim_country (key = country_code) - country_name and geo_type come from here
CREATE VIEW gold.v_dim_country AS
SELECT
    c.country_code,
    c.country_name,
    c.geo_type
FROM silver.country c;
GO
------3)DDL - v_dim_drug (key = generic_name) + one class-level member for the 'GLP-1' search term
CREATE VIEW gold.v_dim_drug AS
SELECT
    d.generic_name,
    d.brand_names,
    d.manufacturer,
    d.indication,
    REPLACE(d.indication, ' (investigational)', '')                         AS indication_clean,
    CASE WHEN d.indication LIKE '%type-2-diabetes%' THEN 1 ELSE 0 END       AS treats_type2_diabetes,
    CASE WHEN d.indication LIKE '%obesity%'         THEN 1 ELSE 0 END       AS treats_obesity,
    d.fda_first_approval_date,
    YEAR(d.fda_first_approval_date)                                         AS fda_approval_year,
    d.is_investigational,
    CASE
        WHEN d.is_investigational = 1                 THEN 'Investigational'
        WHEN d.drug_class LIKE '%(discontinued)%'     THEN 'Discontinued'
        ELSE 'Marketed'
    END                                                                     AS drug_status,
    d.drug_class,
    REPLACE(d.drug_class, ' (discontinued)', '')                            AS drug_class_clean
FROM silver.drugs_overview d
UNION ALL
SELECT
    'General (GLP-1)', 'Not applicable', 'Not applicable', 'Class-level (no specific drug)',
    'Class-level (no specific drug)', 0, 0,
    CAST(NULL AS DATE), CAST(NULL AS INT), CAST(0 AS BIT),
    'Class-level', 'GLP-1 receptor agonists (all)', 'GLP-1 receptor agonists (all)';
GO
------4)DDL - v_dim_brand (key = brand_name) - one row per brand, split from drugs_overview.brand_names
CREATE VIEW gold.v_dim_brand AS
SELECT
    UPPER(TRIM(s.value)) AS brand_name,
    d.generic_name
FROM silver.drugs_overview d
CROSS APPLY STRING_SPLIT(d.brand_names, ';') s
WHERE d.brand_names <> 'Not Marketed'
  AND TRIM(s.value) <> ''
UNION ALL
SELECT 'GLP-1', 'General (GLP-1)';
GO
------5)DDL - v_dim_company (key = company_name) - links drug manufacturers, trial sponsors and stock tickers
CREATE VIEW gold.v_dim_company AS
SELECT
    m.company_name,
    t.ticker,
    CASE WHEN t.ticker IS NULL THEN 'No' ELSE 'Yes' END AS has_stock_data,
    m.company_type
FROM (
    SELECT DISTINCT manufacturer AS company_name, 'Manufacturer' AS company_type
    FROM silver.drugs_overview
    UNION ALL
    SELECT 'Other', 'Other sponsors'
) m
LEFT JOIN (
    SELECT DISTINCT company_name, ticker
    FROM silver.stock_prices
) t
    ON t.company_name = m.company_name;
GO
------6)DDL - v_dim_patient (key = patient_key = sex | age_group)
CREATE VIEW gold.v_dim_patient AS
SELECT DISTINCT
    CONCAT(patient_sex, ' | ', age_group) AS patient_key,
    patient_sex,
    age_group,
    CASE age_group
        WHEN '0-18'     THEN 1
        WHEN '19-44'    THEN 2
        WHEN '45-64'    THEN 3
        WHEN 'above 64' THEN 4
        ELSE 5
    END AS age_group_order
FROM silver.adverse_events;
GO
------7)DDL - v_dim_reaction (key = reaction)
CREATE VIEW gold.v_dim_reaction AS
SELECT DISTINCT reaction
FROM silver.adverse_events;
GO
------8)DDL - v_dim_outcome (key = outcome)
CREATE VIEW gold.v_dim_outcome AS
SELECT DISTINCT
    reaction_outcome AS outcome,
    CASE reaction_outcome
        WHEN 'Recovered/resolved'                THEN 1
        WHEN 'Recovered/resolved with sequelae'  THEN 2
        WHEN 'Recovering/resolving'              THEN 3
        WHEN 'Not recovered/not resolved'        THEN 4
        WHEN 'Fatal'                             THEN 5
        ELSE 6
    END AS outcome_order
FROM silver.adverse_events;
GO
------9)DDL - v_dim_phase (key = phase)
CREATE VIEW gold.v_dim_phase AS
SELECT DISTINCT
    phase,
    CASE phase
        WHEN 'Early Phase 1'     THEN 1
        WHEN 'Phase 1'           THEN 2
        WHEN 'Phase 1, Phase 2'  THEN 3
        WHEN 'Phase 2'           THEN 4
        WHEN 'Phase 2, Phase 3'  THEN 5
        WHEN 'Phase 3'           THEN 6
        WHEN 'Phase 4'           THEN 7
        ELSE 8
    END AS phase_order
FROM silver.clinical_trials;
GO
------10)DDL - v_dim_trial_status (key = overall_status)
CREATE VIEW gold.v_dim_trial_status AS
SELECT DISTINCT overall_status
FROM silver.clinical_trials;
GO
------FACTS  
------1)DDL - v_fact_adverse_event (grain: one row per report x reaction)
CREATE VIEW gold.v_fact_adverse_event AS
SELECT
    a.safetyreportid,
    a.receive_date,
    a.generic_name,
    a.brand_queried                                  AS brand_name,
    a.country                                        AS country_code,
    CONCAT(a.patient_sex, ' | ', a.age_group)        AS patient_key,
    a.reaction,
    a.reaction_outcome                               AS outcome,
    a.patient_age,
    a.patient_age_unit,
    a.patient_weight_kg,
    a.serious,
    a.seriousness_death,
    a.seriousness_lifethreatening,
    a.seriousness_hospitalization,
    a.seriousness_disabling,
    CASE WHEN a.reaction_outcome = 'Fatal' THEN 1 ELSE 0 END AS is_fatal_outcome
FROM silver.adverse_events a;
GO
------2)DDL - v_fact_clinical_trial (grain: one row per trial)
CREATE VIEW gold.v_fact_clinical_trial AS
SELECT
    t.nct_id,
    t.start_date,
    t.completion_date,
    t.drug_query          AS generic_name,
    t.sponsor_group       AS company_name,
    t.phase,
    t.overall_status,
    t.study_type,
    t.brief_title,
    t.lead_sponsor,
    t.conditions,
    t.enrollment,
    t.enrollment_category,
    t.zero_enrollment_flag,
    t.duration_months,
    t.is_completed,
    t.[year]              AS start_year,
    t.t2d,
    t.t1d,
    t.healthy,
    t.obesity_overweight,
    t.total_condition
FROM silver.clinical_trials t;
GO
------3)DDL - v_fact_search_interest (grain: month x country/region x search term)
CREATE VIEW gold.v_fact_search_interest AS
SELECT
    s.[date]              AS search_date,
    s.geo                 AS country_code,
    s.generic_name,
    UPPER(s.term)         AS brand_name,
    s.term,
    s.search_interest
FROM silver.search_trends s;
GO
------4)DDL - v_fact_stock_price (grain: trading day x ticker)
CREATE VIEW gold.v_fact_stock_price AS
SELECT
    p.[date]              AS trade_date,
    p.ticker,
    p.company_name,
    p.[open],
    p.high,
    p.low,
    p.[close],
    p.adj_close,
    p.volume,
    p.daily_change,
    p.market_status,
    p.total_traded_value
FROM silver.stock_prices p;
GO
------VALIDATION
------VALIDATION 1: gold vs the cleaned Excel files / silver (every row must be OK)
SELECT [Metric], [Gold_Value], [Expected_Value],
       CASE WHEN ABS([Gold_Value] - [Expected_Value]) < 0.01 THEN 'OK' ELSE 'CHECK' END AS [Status]
FROM (
    SELECT 'v_fact_adverse_event: rows' AS [Metric], CAST(COUNT(*) AS DECIMAL(38,3)) AS [Gold_Value], CAST(149209 AS DECIMAL(38,3)) AS [Expected_Value] FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_adverse_event: SUM(patient_age)',   SUM(CAST(patient_age AS BIGINT)),   5327262 FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_adverse_event: SUM(serious)',       SUM(CAST(serious AS INT)),          56817   FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_adverse_event: SUM(seriousness_death)', SUM(CAST(seriousness_death AS INT)), 5669 FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_adverse_event: SUM(is_fatal_outcome)',  SUM(is_fatal_outcome),          1580    FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_adverse_event: distinct reports',   COUNT(DISTINCT safetyreportid),     54170   FROM gold.v_fact_adverse_event
    UNION ALL SELECT 'v_fact_clinical_trial: rows',              COUNT(*),                           1953    FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(enrollment)',   SUM(CAST(enrollment AS BIGINT)),    34596483 FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(duration_months)', SUM(CAST(duration_months AS BIGINT)), 30012 FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(is_completed)', SUM(CAST(is_completed AS INT)),     1172    FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_search_interest: rows',             COUNT(*),                           3500    FROM gold.v_fact_search_interest
    UNION ALL SELECT 'v_fact_search_interest: SUM(search_interest)', SUM(CAST(search_interest AS BIGINT)), 35244 FROM gold.v_fact_search_interest
    UNION ALL SELECT 'v_fact_stock_price: rows',                 COUNT(*),                           4680    FROM gold.v_fact_stock_price
    UNION ALL SELECT 'v_fact_stock_price: SUM(close)',           SUM([close]),                       972988.14 FROM gold.v_fact_stock_price
    UNION ALL SELECT 'v_fact_stock_price: SUM(total_traded_value)', SUM(total_traded_value),         3651868244643.00 FROM gold.v_fact_stock_price
    UNION ALL SELECT 'adverse_events with country_name = Unknown', COUNT(*),                         6038
        FROM gold.v_fact_adverse_event f JOIN gold.v_dim_country c ON c.country_code = f.country_code WHERE c.country_name = 'Unknown'
    UNION ALL SELECT 'search_interest rows with geo_type = Region', COUNT(*),                        500
        FROM gold.v_fact_search_interest f JOIN gold.v_dim_country c ON c.country_code = f.country_code WHERE c.geo_type = 'Region'
    UNION ALL SELECT 'v_dim_date: rows',            COUNT(*), 18628 FROM gold.v_dim_date
    UNION ALL SELECT 'v_dim_country: rows',         COUNT(*), 75    FROM gold.v_dim_country
    UNION ALL SELECT 'v_dim_drug: rows',            COUNT(*), 11    FROM gold.v_dim_drug
    UNION ALL SELECT 'v_dim_brand: rows',           COUNT(*), 13    FROM gold.v_dim_brand
    UNION ALL SELECT 'v_dim_company: rows',         COUNT(*), 6     FROM gold.v_dim_company
    UNION ALL SELECT 'v_dim_patient: rows',         COUNT(*), 15    FROM gold.v_dim_patient
    UNION ALL SELECT 'v_dim_reaction: rows',        COUNT(*), 4604  FROM gold.v_dim_reaction
    UNION ALL SELECT 'v_dim_outcome: rows',         COUNT(*), 6     FROM gold.v_dim_outcome
    UNION ALL SELECT 'v_dim_phase: rows',           COUNT(*), 8     FROM gold.v_dim_phase
    UNION ALL SELECT 'v_dim_trial_status: rows',    COUNT(*), 9     FROM gold.v_dim_trial_status
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(t2d)',                SUM(t2d),                 924  FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(t1d)',                SUM(t1d),                 84   FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(healthy)',            SUM(healthy),             133  FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(obesity_overweight)', SUM(obesity_overweight),  553  FROM gold.v_fact_clinical_trial
    UNION ALL SELECT 'v_fact_clinical_trial: SUM(total_condition)',    SUM(total_condition),     1694 FROM gold.v_fact_clinical_trial
) V;
GO
------VALIDATION 2: dimension keys are unique (every duplicate count must be 0)
SELECT [Dimension_Key], [Duplicate_Keys],
       CASE WHEN [Duplicate_Keys] = 0 THEN 'OK' ELSE 'CHECK' END AS [Status]
FROM (
    SELECT 'v_dim_date.full_date' AS [Dimension_Key], COUNT(*) AS [Duplicate_Keys] FROM (SELECT full_date FROM gold.v_dim_date GROUP BY full_date HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_country.country_code',     COUNT(*) FROM (SELECT country_code FROM gold.v_dim_country GROUP BY country_code HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_drug.generic_name',        COUNT(*) FROM (SELECT generic_name FROM gold.v_dim_drug GROUP BY generic_name HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_brand.brand_name',         COUNT(*) FROM (SELECT brand_name FROM gold.v_dim_brand GROUP BY brand_name HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_company.company_name',     COUNT(*) FROM (SELECT company_name FROM gold.v_dim_company GROUP BY company_name HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_patient.patient_key',      COUNT(*) FROM (SELECT patient_key FROM gold.v_dim_patient GROUP BY patient_key HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_reaction.reaction',        COUNT(*) FROM (SELECT reaction FROM gold.v_dim_reaction GROUP BY reaction HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_outcome.outcome',          COUNT(*) FROM (SELECT outcome FROM gold.v_dim_outcome GROUP BY outcome HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_phase.phase',              COUNT(*) FROM (SELECT phase FROM gold.v_dim_phase GROUP BY phase HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_dim_trial_status.overall_status', COUNT(*) FROM (SELECT overall_status FROM gold.v_dim_trial_status GROUP BY overall_status HAVING COUNT(*) > 1) x
    UNION ALL SELECT 'v_fact_clinical_trial.nct_id',   COUNT(*) FROM (SELECT nct_id FROM gold.v_fact_clinical_trial GROUP BY nct_id HAVING COUNT(*) > 1) x
) V;
GO
------VALIDATION 3: every fact key exists in its dimension (every orphan count must be 0)
SELECT [Relationship], [Orphan_Rows],
       CASE WHEN [Orphan_Rows] = 0 THEN 'OK' ELSE 'CHECK' END AS [Status]
FROM (
    -- adverse events
    SELECT 'fact_adverse_event.receive_date -> dim_date' AS [Relationship], COUNT(*) AS [Orphan_Rows]
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_date d ON d.full_date = f.receive_date WHERE d.full_date IS NULL
    UNION ALL SELECT 'fact_adverse_event.country_code -> dim_country', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_country d ON d.country_code = f.country_code WHERE d.country_code IS NULL
    UNION ALL SELECT 'fact_adverse_event.generic_name -> dim_drug', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_drug d ON d.generic_name = f.generic_name WHERE d.generic_name IS NULL
    UNION ALL SELECT 'fact_adverse_event.brand_name -> dim_brand', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_brand d ON d.brand_name = f.brand_name WHERE d.brand_name IS NULL
    UNION ALL SELECT 'fact_adverse_event.patient_key -> dim_patient', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_patient d ON d.patient_key = f.patient_key WHERE d.patient_key IS NULL
    UNION ALL SELECT 'fact_adverse_event.reaction -> dim_reaction', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_reaction d ON d.reaction = f.reaction WHERE d.reaction IS NULL
    UNION ALL SELECT 'fact_adverse_event.outcome -> dim_outcome', COUNT(*)
        FROM gold.v_fact_adverse_event f LEFT JOIN gold.v_dim_outcome d ON d.outcome = f.outcome WHERE d.outcome IS NULL
    -- clinical trials
    UNION ALL SELECT 'fact_clinical_trial.start_date -> dim_date', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_date d ON d.full_date = f.start_date WHERE f.start_date IS NOT NULL AND d.full_date IS NULL
    UNION ALL SELECT 'fact_clinical_trial.completion_date -> dim_date', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_date d ON d.full_date = f.completion_date WHERE f.completion_date IS NOT NULL AND d.full_date IS NULL
    UNION ALL SELECT 'fact_clinical_trial.generic_name -> dim_drug', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_drug d ON d.generic_name = f.generic_name WHERE d.generic_name IS NULL
    UNION ALL SELECT 'fact_clinical_trial.company_name -> dim_company', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_company d ON d.company_name = f.company_name WHERE d.company_name IS NULL
    UNION ALL SELECT 'fact_clinical_trial.phase -> dim_phase', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_phase d ON d.phase = f.phase WHERE d.phase IS NULL
    UNION ALL SELECT 'fact_clinical_trial.overall_status -> dim_trial_status', COUNT(*)
        FROM gold.v_fact_clinical_trial f LEFT JOIN gold.v_dim_trial_status d ON d.overall_status = f.overall_status WHERE d.overall_status IS NULL
    -- search interest
    UNION ALL SELECT 'fact_search_interest.search_date -> dim_date', COUNT(*)
        FROM gold.v_fact_search_interest f LEFT JOIN gold.v_dim_date d ON d.full_date = f.search_date WHERE d.full_date IS NULL
    UNION ALL SELECT 'fact_search_interest.country_code -> dim_country', COUNT(*)
        FROM gold.v_fact_search_interest f LEFT JOIN gold.v_dim_country d ON d.country_code = f.country_code WHERE d.country_code IS NULL
    UNION ALL SELECT 'fact_search_interest.generic_name -> dim_drug', COUNT(*)
        FROM gold.v_fact_search_interest f LEFT JOIN gold.v_dim_drug d ON d.generic_name = f.generic_name WHERE d.generic_name IS NULL
    UNION ALL SELECT 'fact_search_interest.brand_name -> dim_brand', COUNT(*)
        FROM gold.v_fact_search_interest f LEFT JOIN gold.v_dim_brand d ON d.brand_name = f.brand_name WHERE d.brand_name IS NULL
    -- stock prices
    UNION ALL SELECT 'fact_stock_price.trade_date -> dim_date', COUNT(*)
        FROM gold.v_fact_stock_price f LEFT JOIN gold.v_dim_date d ON d.full_date = f.trade_date WHERE d.full_date IS NULL
    UNION ALL SELECT 'fact_stock_price.company_name -> dim_company', COUNT(*)
        FROM gold.v_fact_stock_price f LEFT JOIN gold.v_dim_company d ON d.company_name = f.company_name WHERE d.company_name IS NULL
    -- dimension to dimension
    UNION ALL SELECT 'dim_brand.generic_name -> dim_drug', COUNT(*)
        FROM gold.v_dim_brand b LEFT JOIN gold.v_dim_drug d ON d.generic_name = b.generic_name WHERE d.generic_name IS NULL
) V;
GO