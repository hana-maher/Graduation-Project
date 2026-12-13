USE GLP1_DW;
GO
------0. Clean up
DROP TABLE IF EXISTS silver.adverse_events;
DROP TABLE IF EXISTS silver.clinical_trials;
DROP TABLE IF EXISTS silver.drugs_overview;
DROP TABLE IF EXISTS silver.search_trends;
DROP TABLE IF EXISTS silver.stock_prices;
DROP TABLE IF EXISTS silver.country;
GO
------1. Helper function: round half to even (banker's rounding)
CREATE OR ALTER FUNCTION silver.fn_round_half_even (@value DECIMAL(30,16), @digits TINYINT)
RETURNS DECIMAL(30,16)
AS
BEGIN
    DECLARE @step      DECIMAL(30,16) = 1.0 / POWER(10, @digits);   
    DECLARE @truncated DECIMAL(30,16) = ROUND(@value, @digits, 1);  
    DECLARE @remainder DECIMAL(30,16) = @value - @truncated;
    DECLARE @result    DECIMAL(30,16);
    SET @result = CASE
        WHEN @remainder < @step / 2 THEN @truncated                 
        WHEN @remainder > @step / 2 THEN @truncated + @step         
        WHEN CAST(ROUND(@truncated / @step, 0) AS BIGINT) % 2 = 0 THEN @truncated   
        ELSE @truncated + @step
    END;
    RETURN @result;    
END;
GO
------2. DDL
CREATE TABLE silver.country
( country_code VARCHAR(10)  PRIMARY KEY,
  country_name VARCHAR(100) NOT NULL,
  geo_type     VARCHAR(20)  NOT NULL
);
CREATE TABLE silver.adverse_events
(   safetyreportid               INT           NOT NULL,
    generic_name                 VARCHAR(50)   NOT NULL,
    brand_queried                VARCHAR(50)   NOT NULL,
    receive_date                 DATE          NOT NULL,
    country                      VARCHAR(10)   NOT NULL,
    serious                      BIT           NOT NULL,
    seriousness_death            BIT           NOT NULL,
    seriousness_lifethreatening  BIT           NOT NULL,
    seriousness_hospitalization  BIT           NOT NULL,
    seriousness_disabling        BIT           NOT NULL,
    patient_age                  INT           NULL CHECK (patient_age >= 0),
    age_group                    VARCHAR(20)   NOT NULL,
    patient_age_unit             VARCHAR(20)   NULL,
    patient_sex                  VARCHAR(20)   NULL,
    patient_weight_kg            DECIMAL(10,3) NULL CHECK (patient_weight_kg > 0),
    reaction                     VARCHAR(200)  NOT NULL,
    reaction_outcome             VARCHAR(50)   NULL
);
CREATE TABLE silver.clinical_trials
(   drug_query            VARCHAR(50)    NOT NULL,
    nct_id                VARCHAR(20)    PRIMARY KEY,
    brief_title           NVARCHAR(500)  NULL,
    overall_status        VARCHAR(50)    NULL,
    start_date            DATE           NULL,
    completion_date       DATE           NULL,
    phase                 VARCHAR(50)    NOT NULL,
    study_type            VARCHAR(50)    NULL,
    enrollment            INT            NULL CHECK (enrollment >= 0),
    conditions            NVARCHAR(1000) NULL,
    lead_sponsor          NVARCHAR(500)  NULL,
    duration_months       INT            NULL CHECK (duration_months >= 0),
    is_completed          BIT            NOT NULL,
    [year]                INT            NULL,
    enrollment_category   VARCHAR(10)    NOT NULL,
    zero_enrollment_flag  VARCHAR(3)     NOT NULL,
    normalized_condition  NVARCHAR(1000) NULL,
    t2d                   INT            NOT NULL,
    t1d                   INT            NOT NULL,
    healthy               INT            NOT NULL,
    obesity_overweight    INT            NOT NULL,
    total_condition       INT            NOT NULL,
    sponsor_group         VARCHAR(20)    NOT NULL
);
CREATE TABLE silver.drugs_overview
(   generic_name             VARCHAR(50)  PRIMARY KEY,
    brand_names              VARCHAR(200) NOT NULL,
    manufacturer             VARCHAR(100) NOT NULL,
    indication               VARCHAR(100) NULL,
    fda_first_approval_date  DATE         NULL,
    is_investigational       BIT          NOT NULL,
    drug_class               VARCHAR(150) NULL
);
CREATE TABLE silver.search_trends
(   [date]           DATE         NOT NULL,
    geo              VARCHAR(10)  NOT NULL,
    term             VARCHAR(50)  NOT NULL,
    search_interest  INT          NOT NULL CHECK (search_interest BETWEEN 0 AND 100),
    generic_name     VARCHAR(50)  NOT NULL,
    PRIMARY KEY ([date], geo, term)
);
CREATE TABLE silver.stock_prices
(   [date]              DATE          NOT NULL,
    ticker              VARCHAR(10)   NOT NULL,
    company             VARCHAR(100)  NOT NULL,
    [open]              DECIMAL(18,2) NOT NULL,
    high                DECIMAL(18,2) NOT NULL,
    low                 DECIMAL(18,2) NOT NULL,
    [close]             DECIMAL(18,2) NOT NULL,
    adj_close           DECIMAL(18,2) NOT NULL,
    volume              BIGINT        NOT NULL CHECK (volume > 0),
    [year]              INT           NOT NULL,
    daily_change        DECIMAL(18,2) NOT NULL,
    market_status       VARCHAR(10)   NOT NULL,
    total_traded_value  DECIMAL(24,2) NOT NULL,
    month_name          VARCHAR(10)   NOT NULL,
    company_name        VARCHAR(50)   NULL,
    PRIMARY KEY ([date], ticker)
);
GO
------3. DML - country lookup (same 75 rows as the Dim_Country table in Power Query)
INSERT INTO silver.country (country_code, country_name, geo_type)
VALUES
    ('AE', 'United Arab Emirates', 'Country'),
    ('AR', 'Argentina', 'Country'),
    ('AT', 'Austria', 'Country'),
    ('AU', 'Australia', 'Country'),
    ('BE', 'Belgium', 'Country'),
    ('BG', 'Bulgaria', 'Country'),
    ('BR', 'Brazil', 'Country'),
    ('CA', 'Canada', 'Country'),
    ('CH', 'Switzerland', 'Country'),
    ('CL', 'Chile', 'Country'),
    ('CN', 'China', 'Country'),
    ('CO', 'Colombia', 'Country'),
    ('CR', 'Costa Rica', 'Country'),
    ('CZ', 'Czech Republic', 'Country'),
    ('DE', 'Germany', 'Country'),
    ('DK', 'Denmark', 'Country'),
    ('DZ', 'Algeria', 'Country'),
    ('EE', 'Estonia', 'Country'),
    ('EG', 'Egypt', 'Country'),
    ('ES', 'Spain', 'Country'),
    ('EU', 'European Union', 'Region'),
    ('FI', 'Finland', 'Country'),
    ('FR', 'France', 'Country'),
    ('GB', 'United Kingdom', 'Country'),
    ('GR', 'Greece', 'Country'),
    ('HK', 'Hong Kong', 'Country'),
    ('HR', 'Croatia', 'Country'),
    ('HU', 'Hungary', 'Country'),
    ('IE', 'Ireland', 'Country'),
    ('IL', 'Israel', 'Country'),
    ('IN', 'India', 'Country'),
    ('IQ', 'Iraq', 'Country'),
    ('IR', 'Iran', 'Country'),
    ('IS', 'Iceland', 'Country'),
    ('IT', 'Italy', 'Country'),
    ('JO', 'Jordan', 'Country'),
    ('JP', 'Japan', 'Country'),
    ('KR', 'South Korea', 'Country'),
    ('KW', 'Kuwait', 'Country'),
    ('LB', 'Lebanon', 'Country'),
    ('LK', 'Sri Lanka', 'Country'),
    ('LT', 'Lithuania', 'Country'),
    ('LU', 'Luxembourg', 'Country'),
    ('LV', 'Latvia', 'Country'),
    ('LY', 'Libya', 'Country'),
    ('MA', 'Morocco', 'Country'),
    ('MX', 'Mexico', 'Country'),
    ('MY', 'Malaysia', 'Country'),
    ('NL', 'Netherlands', 'Country'),
    ('NO', 'Norway', 'Country'),
    ('NZ', 'New Zealand', 'Country'),
    ('OM', 'Oman', 'Country'),
    ('PE', 'Peru', 'Country'),
    ('PH', 'Philippines', 'Country'),
    ('PK', 'Pakistan', 'Country'),
    ('PL', 'Poland', 'Country'),
    ('PR', 'Puerto Rico', 'Country'),
    ('PT', 'Portugal', 'Country'),
    ('QA', 'Qatar', 'Country'),
    ('RO', 'Romania', 'Country'),
    ('RU', 'Russia', 'Country'),
    ('SA', 'Saudi Arabia', 'Country'),
    ('SE', 'Sweden', 'Country'),
    ('SG', 'Singapore', 'Country'),
    ('SI', 'Slovenia', 'Country'),
    ('TH', 'Thailand', 'Country'),
    ('TR', 'Turkey', 'Country'),
    ('TT', 'Trinidad and Tobago', 'Country'),
    ('TW', 'Taiwan', 'Country'),
    ('UA', 'Ukraine', 'Country'),
    ('UNK', 'Unknown', 'Unknown'),
    ('US', 'United States', 'Country'),
    ('VN', 'Vietnam', 'Country'),
    ('WORLD', 'World', 'Region'),
    ('ZA', 'South Africa', 'Country');
GO
------4. DML - adverse_events
INSERT INTO silver.adverse_events
(   safetyreportid, generic_name, brand_queried, receive_date, country,
    serious, seriousness_death, seriousness_lifethreatening, seriousness_hospitalization, seriousness_disabling,
    patient_age, age_group, patient_age_unit, patient_sex, patient_weight_kg,
    reaction, reaction_outcome
)
SELECT
    TRY_CAST(TRIM(b.safetyreportid) AS INT),
    TRIM(b.generic_name),
    TRIM(b.brand_queried),
    TRY_CONVERT(DATE, NULLIF(TRIM(b.receive_date), '')),
    c.code,                                                        
    CASE WHEN TRIM(b.serious)                     = 'True' THEN 1 ELSE 0 END,
    CASE WHEN TRIM(b.seriousness_death)           = 'True' THEN 1 ELSE 0 END,
    CASE WHEN TRIM(b.seriousness_lifethreatening) = 'True' THEN 1 ELSE 0 END,
    CASE WHEN TRIM(b.seriousness_hospitalization) = 'True' THEN 1 ELSE 0 END,
    CASE WHEN TRIM(b.seriousness_disabling)       = 'True' THEN 1 ELSE 0 END,
    r.age,
    CASE                                                          
        WHEN r.age IS NULL THEN 'Unknown'
        WHEN r.age <= 18   THEN '0-18'
        WHEN r.age <= 44   THEN '19-44'
        WHEN r.age <= 64   THEN '45-64'
        ELSE 'above 64'
    END,
    TRIM(b.patient_age_unit),
    TRIM(b.patient_sex),
    TRY_CAST(NULLIF(TRIM(b.patient_weight_kg), '') AS DECIMAL(10,3)),
    TRIM(b.reaction),
    TRIM(b.reaction_outcome)
FROM bronze.adverse_events b
CROSS APPLY (SELECT REPLACE(REPLACE(REPLACE(TRIM(b.country), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS code) c
CROSS APPLY (SELECT TRY_CAST(NULLIF(TRIM(b.patient_age), '') AS DECIMAL(30,16)) AS raw_age) a
CROSS APPLY (SELECT CASE
                        WHEN a.raw_age IS NULL THEN NULL
                        WHEN a.raw_age = FLOOR(a.raw_age) THEN CAST(a.raw_age AS INT)
                        ELSE CAST(silver.fn_round_half_even(a.raw_age, 0) AS INT)   -- 40.5 -> 40, 37.5 -> 38
                    END AS age) r;
GO
------5. DML - clinical_trials
INSERT INTO silver.clinical_trials
(   drug_query, nct_id, brief_title, overall_status, start_date, completion_date, phase, study_type,
    enrollment, conditions, lead_sponsor, duration_months, is_completed, [year],
    enrollment_category, zero_enrollment_flag, normalized_condition,
    t2d, t1d, healthy, obesity_overweight, total_condition, sponsor_group
)
SELECT
    t.drug_query,
    TRIM(b.nct_id),
    t.brief_title,
    CASE t.overall_status                                    -- underscores removed + Proper Case
        WHEN 'ACTIVE_NOT_RECRUITING'   THEN 'Active Not Recruiting'
        WHEN 'COMPLETED'               THEN 'Completed'
        WHEN 'ENROLLING_BY_INVITATION' THEN 'Enrolling By Invitation'
        WHEN 'NOT_YET_RECRUITING'      THEN 'Not Yet Recruiting'
        WHEN 'RECRUITING'              THEN 'Recruiting'
        WHEN 'SUSPENDED'               THEN 'Suspended'
        WHEN 'TERMINATED'              THEN 'Terminated'
        WHEN 'UNKNOWN'                 THEN 'Unknown'
        WHEN 'WITHDRAWN'               THEN 'Withdrawn'
        ELSE REPLACE(t.overall_status, '_', ' ')
    END,
    x.sd,
    x.cd,
    CASE                                                           -- blank (observational) and 'NA' -> 'Not Applicable'
        WHEN NULLIF(t.phase, '') IS NULL OR t.phase = 'NA' THEN 'Not Applicable'
        ELSE REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(UPPER(t.phase),
                'EARLY_PHASE', 'Early Phase '),
                'PHASE1', 'Phase 1'),
                'PHASE2', 'Phase 2'),
                'PHASE3', 'Phase 3'),
                'PHASE4', 'Phase 4')
    END,
    t.study_type,
    x.enr,
    REPLACE(REPLACE(t.conditions, '&Amp;', '&'), '&gt;', '>'),   -- HTML entities fixed
    t.lead_sponsor,
    CASE WHEN x.sd IS NULL OR x.cd IS NULL THEN NULL
         ELSE CAST(ROUND(CAST(DATEDIFF(DAY, x.sd, x.cd) AS DECIMAL(12,4)) / 30.44, 0) AS INT) END,   -- Duration_Months
    CASE WHEN t.overall_status = 'COMPLETED' THEN 1 ELSE 0 END,                                  -- Is_Completed
    YEAR(x.sd),                                                                                         -- Year (of start date)
    CASE WHEN x.enr <= 50 THEN 'Small' WHEN x.enr <= 300 THEN 'Medium' ELSE 'Large' END,               -- Enrollment_Category
    CASE WHEN x.enr = 0 THEN 'Yes' ELSE 'No' END,                                                       -- Zero_Enrollment_Flag
    x.norm,
    f.t2d, f.t1d, f.healthy, f.obesity_overweight,
    f.t2d + f.t1d + f.healthy + f.obesity_overweight,
    CASE t.lead_sponsor
        WHEN 'Eli Lilly and Company' THEN 'Eli Lilly'
        WHEN 'Novo Nordisk A/S'      THEN 'Novo Nordisk'
        ELSE 'Other'
    END
FROM bronze.clinical_trials b
CROSS APPLY (                                                  -- Text.Trim + Text.Clean on the 7 text columns
    SELECT
        REPLACE(REPLACE(REPLACE(TRIM(b.drug_query), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS drug_query,
        REPLACE(REPLACE(REPLACE(TRIM(b.brief_title), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS brief_title,
        REPLACE(REPLACE(REPLACE(TRIM(b.overall_status), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS overall_status,
        REPLACE(REPLACE(REPLACE(TRIM(b.phase), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS phase,
        REPLACE(REPLACE(REPLACE(TRIM(b.study_type), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS study_type,
        REPLACE(REPLACE(REPLACE(TRIM(b.conditions), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS conditions,
        REPLACE(REPLACE(REPLACE(TRIM(b.lead_sponsor), CHAR(9), ''), CHAR(10), ''), CHAR(13), '') AS lead_sponsor
) t
CROSS APPLY (
    SELECT
        TRY_CONVERT(DATE, NULLIF(TRIM(b.start_date), ''))      AS sd,
        TRY_CONVERT(DATE, NULLIF(TRIM(b.completion_date), '')) AS cd,
        TRY_CAST(NULLIF(TRIM(b.enrollment), '') AS INT)        AS enr,
        -- Normalized_Condition: lower case, remove " - , ( ) / & ." then fix roman numerals
        REPLACE(REPLACE(REPLACE(
            REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                LOWER(t.conditions),
                ' ', ''), '-', ''), ',', ''), '(', ''), ')', ''), '/', ''), '&', ''), '.', ''),
            'withouttype2diabetes', ''),
            'typeii', 'type2'),
            'typei', 'type1')                                  AS norm
) x
CROSS APPLY (
    SELECT
        CASE WHEN x.norm LIKE '%type2%' OR x.norm LIKE '%t2d%' OR x.norm LIKE '%niddm%'
               OR x.norm LIKE '%noninsulindependent%' OR x.norm LIKE '%adultonset%' THEN 1 ELSE 0 END AS t2d,
        CASE WHEN x.norm LIKE '%type1%' OR x.norm LIKE '%t1d%' THEN 1 ELSE 0 END                      AS t1d,
        CASE WHEN x.norm LIKE '%healthy%' THEN 1 ELSE 0 END                                           AS healthy,
        CASE WHEN x.norm LIKE '%obes%' OR x.norm LIKE '%overweight%' OR x.norm LIKE '%adiposity%'
               OR x.norm LIKE '%bmi>40%' OR x.norm LIKE '%bmigreaterthan30%' THEN 1 ELSE 0 END        AS obesity_overweight
) f;
GO
------6. DML - drugs_overview
INSERT INTO silver.drugs_overview
(
    generic_name, brand_names, manufacturer, indication, fda_first_approval_date, is_investigational, drug_class
)
SELECT
    TRIM(generic_name),
    CASE WHEN NULLIF(TRIM(brand_names), '') IS NULL THEN 'Not Marketed' ELSE TRIM(brand_names) END,
    TRIM(manufacturer),
    TRIM(indication),
    TRY_CONVERT(DATE, NULLIF(TRIM(fda_first_approval_date), '')),
    CASE WHEN TRIM(is_investigational) = 'True' THEN 1 ELSE 0 END,
    TRIM(drug_class)
FROM bronze.drugs_overview;
GO
------7. DML - search_trends
INSERT INTO silver.search_trends
(
    [date], geo, term, search_interest, generic_name
)
SELECT
    TRY_CONVERT(DATE, TRIM(b.[date])),
    TRIM(b.geo),
    TRIM(b.term),
    TRY_CAST(TRIM(b.search_interest) AS INT),
    CASE
        WHEN TRIM(b.term) IN ('Ozempic', 'Wegovy')    THEN 'semaglutide'
        WHEN TRIM(b.term) IN ('Mounjaro', 'Zepbound') THEN 'tirzepatide'
        ELSE 'General (GLP-1)'
    END
FROM bronze.search_trends b;
GO
------8. DML - stock_prices
INSERT INTO silver.stock_prices
(   [date], ticker, company, [open], high, low, [close], adj_close, volume,
    [year], daily_change, market_status, total_traded_value, month_name, company_name
)
SELECT
    d.dt,
    TRIM(b.ticker),
    TRIM(b.company),
    p.o, p.h, p.l, p.c, p.ac,
    v.volume,
    YEAR(d.dt),
    p.c - p.o,                                                     -- Daily_Change (on the rounded prices)
    CASE WHEN p.c - p.o > 0 THEN 'Bullish' WHEN p.c - p.o < 0 THEN 'Bearish' ELSE 'Flat' END,
    p.c * v.volume,                                                -- Total_Traded_Value
    CHOOSE(MONTH(d.dt), 'January','February','March','April','May','June',
                        'July','August','September','October','November','December'),
    CASE TRIM(b.company)
        WHEN 'Novo Nordisk A/S'      THEN 'Novo Nordisk'
        WHEN 'Eli Lilly & Company'   THEN 'Eli Lilly'
        ELSE NULL
    END
FROM bronze.stock_prices b
CROSS APPLY (SELECT TRY_CONVERT(DATE, TRIM(b.[date])) AS dt) d
CROSS APPLY (SELECT TRY_CAST(NULLIF(TRIM(b.volume), '') AS BIGINT) AS volume) v
CROSS APPLY (
    SELECT
        CAST(silver.fn_round_half_even(TRY_CAST(NULLIF(TRIM(b.[open]),    '') AS DECIMAL(30,16)), 2) AS DECIMAL(18,2)) AS o,
        CAST(silver.fn_round_half_even(TRY_CAST(NULLIF(TRIM(b.high),      '') AS DECIMAL(30,16)), 2) AS DECIMAL(18,2)) AS h,
        CAST(silver.fn_round_half_even(TRY_CAST(NULLIF(TRIM(b.low),       '') AS DECIMAL(30,16)), 2) AS DECIMAL(18,2)) AS l,
        CAST(silver.fn_round_half_even(TRY_CAST(NULLIF(TRIM(b.[close]),   '') AS DECIMAL(30,16)), 2) AS DECIMAL(18,2)) AS c,
        CAST(silver.fn_round_half_even(TRY_CAST(NULLIF(TRIM(b.adj_close), '') AS DECIMAL(30,16)), 2) AS DECIMAL(18,2)) AS ac
) p;
GO
------VALIDATION 1: silver vs the cleaned Excel files
SELECT [Metric], [SQL_Value], [Excel_Value],
       CASE WHEN ABS([SQL_Value] - [Excel_Value]) < 0.01 THEN 'OK' ELSE 'CHECK' END AS [Status]
FROM (
    SELECT 'country: rows' AS [Metric], CAST(COUNT(*) AS DECIMAL(38,3)) AS [SQL_Value], CAST(75 AS DECIMAL(38,3)) AS [Excel_Value] FROM silver.country
    UNION ALL
    -- adverse_events
    SELECT 'adverse_events: rows',                CAST(COUNT(*) AS DECIMAL(38,3)),                      149209   FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: distinct reports',   COUNT(DISTINCT safetyreportid),               54170    FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: non-null ages',      COUNT(patient_age),                           94392    FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: SUM(age)',           SUM(CAST(patient_age AS BIGINT)),             5327262  FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: age group Unknown',  COUNT(*),                                     54817    FROM silver.adverse_events WHERE age_group = 'Unknown'
    UNION ALL SELECT 'adverse_events: age group 0-18',     COUNT(*),                                     307      FROM silver.adverse_events WHERE age_group = '0-18'
    UNION ALL SELECT 'adverse_events: age group 19-44',    COUNT(*),                                     17025    FROM silver.adverse_events WHERE age_group = '19-44'
    UNION ALL SELECT 'adverse_events: age group 45-64',    COUNT(*),                                     50615    FROM silver.adverse_events WHERE age_group = '45-64'
    UNION ALL SELECT 'adverse_events: age group above 64', COUNT(*),                                     26445    FROM silver.adverse_events WHERE age_group = 'above 64'
    UNION ALL SELECT 'adverse_events: SUM(serious)',       SUM(CAST(serious AS INT)),                    56817    FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: SUM(seriousness_death)', SUM(CAST(seriousness_death AS INT)),      5669     FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: country UNK',        COUNT(*),                                     6038     FROM silver.adverse_events WHERE country = 'UNK'
    UNION ALL SELECT 'adverse_events: non-null weights',   COUNT(patient_weight_kg),                     44716    FROM silver.adverse_events
    UNION ALL SELECT 'adverse_events: SUM(weight)',        SUM(patient_weight_kg),                       4827943.428 FROM silver.adverse_events
    -- clinical_trials
    UNION ALL SELECT 'clinical_trials: rows',              COUNT(*),                                     1953     FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: non-null duration', COUNT(duration_months),                       1148     FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(duration)',     SUM(CAST(duration_months AS BIGINT)),         30012    FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(is_completed)', SUM(CAST(is_completed AS INT)),               1172     FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: non-null year',     COUNT([year]),                                1316     FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: category Small',    COUNT(*),                                     681      FROM silver.clinical_trials WHERE enrollment_category = 'Small'
    UNION ALL SELECT 'clinical_trials: category Medium',   COUNT(*),                                     776      FROM silver.clinical_trials WHERE enrollment_category = 'Medium'
    UNION ALL SELECT 'clinical_trials: category Large',    COUNT(*),                                     496      FROM silver.clinical_trials WHERE enrollment_category = 'Large'
    UNION ALL SELECT 'clinical_trials: zero enrollment',   COUNT(*),                                     43       FROM silver.clinical_trials WHERE zero_enrollment_flag = 'Yes'
    UNION ALL SELECT 'clinical_trials: SUM(enrollment)',   SUM(CAST(enrollment AS BIGINT)),              34596483 FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(T2D)',          SUM(t2d),                                     924      FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(T1D)',          SUM(t1d),                                     84       FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(Healthy)',      SUM(healthy),                                 133      FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(Obesity)',      SUM(obesity_overweight),                      553      FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: SUM(Total Condition)', SUM(total_condition),                      1694     FROM silver.clinical_trials
    UNION ALL SELECT 'clinical_trials: sponsor Novo Nordisk', COUNT(*),                                  388      FROM silver.clinical_trials WHERE sponsor_group = 'Novo Nordisk'
    UNION ALL SELECT 'clinical_trials: sponsor Eli Lilly', COUNT(*),                                     207      FROM silver.clinical_trials WHERE sponsor_group = 'Eli Lilly'
    UNION ALL SELECT 'clinical_trials: sponsor Other',     COUNT(*),                                     1358     FROM silver.clinical_trials WHERE sponsor_group = 'Other'
    UNION ALL SELECT 'clinical_trials: phase Not Applicable', COUNT(*),                                  407      FROM silver.clinical_trials WHERE phase = 'Not Applicable'
    -- drugs_overview
    UNION ALL SELECT 'drugs_overview: rows',               COUNT(*),                                     10       FROM silver.drugs_overview
    UNION ALL SELECT 'drugs_overview: Not Marketed',       COUNT(*),                                     3        FROM silver.drugs_overview WHERE brand_names = 'Not Marketed'
    UNION ALL SELECT 'drugs_overview: investigational',    SUM(CAST(is_investigational AS INT)),         3        FROM silver.drugs_overview
    -- search_trends
    UNION ALL SELECT 'search_trends: rows',                COUNT(*),                                     3500     FROM silver.search_trends
    UNION ALL SELECT 'search_trends: SUM(search_interest)', SUM(CAST(search_interest AS BIGINT)),        35244    FROM silver.search_trends
    UNION ALL SELECT 'search_trends: General (GLP-1)',     COUNT(*),                                     700      FROM silver.search_trends WHERE generic_name = 'General (GLP-1)'
    UNION ALL SELECT 'search_trends: WORLD rows',          COUNT(*),                                     500      FROM silver.search_trends WHERE geo = 'WORLD'
    -- stock_prices
    UNION ALL SELECT 'stock_prices: rows',                 COUNT(*),                                     4680     FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: SUM(close)',           SUM([close]),                                 972988.14 FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: SUM(open)',            SUM([open]),                                  972773.64 FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: SUM(daily_change)',    SUM(daily_change),                            214.50   FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: SUM(volume)',          SUM(volume),                                  20808739600 FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: SUM(total_traded_value)', SUM(total_traded_value),                   3651868244643.00 FROM silver.stock_prices
    UNION ALL SELECT 'stock_prices: Bullish',              COUNT(*),                                     2422     FROM silver.stock_prices WHERE market_status = 'Bullish'
    UNION ALL SELECT 'stock_prices: Bearish',              COUNT(*),                                     2217     FROM silver.stock_prices WHERE market_status = 'Bearish'
    UNION ALL SELECT 'stock_prices: Flat',                 COUNT(*),                                     41       FROM silver.stock_prices WHERE market_status = 'Flat'
) V;
GO
------VALIDATION 2: silver vs bronze row counts (no rows lost)
SELECT 'adverse_events' AS [Table],
       (SELECT COUNT(*) FROM bronze.adverse_events)  AS [Bronze_Rows],
       (SELECT COUNT(*) FROM silver.adverse_events)  AS [Silver_Rows]
UNION ALL
SELECT 'clinical_trials',  (SELECT COUNT(*) FROM bronze.clinical_trials),  (SELECT COUNT(*) FROM silver.clinical_trials)
UNION ALL
SELECT 'drugs_overview',   (SELECT COUNT(*) FROM bronze.drugs_overview),   (SELECT COUNT(*) FROM silver.drugs_overview)
UNION ALL
SELECT 'search_trends',    (SELECT COUNT(*) FROM bronze.search_trends),    (SELECT COUNT(*) FROM silver.search_trends)
UNION ALL
SELECT 'stock_prices',     (SELECT COUNT(*) FROM bronze.stock_prices),     (SELECT COUNT(*) FROM silver.stock_prices);
GO
------VALIDATION 3: join keys (all must return 0 rows)
-----1) adverse_events countries missing from the lookup
SELECT DISTINCT country FROM silver.adverse_events
WHERE country NOT IN (SELECT country_code FROM silver.country);
-----2) search_trends geos missing from the lookup
SELECT DISTINCT geo FROM silver.search_trends
WHERE geo NOT IN (SELECT country_code FROM silver.country);
-----3) adverse_events generics missing from drugs_overview
SELECT DISTINCT generic_name FROM silver.adverse_events
WHERE generic_name NOT IN (SELECT generic_name FROM silver.drugs_overview);
-----4) clinical_trials drugs missing from drugs_overview
SELECT DISTINCT drug_query FROM silver.clinical_trials
WHERE drug_query NOT IN (SELECT generic_name FROM silver.drugs_overview);
GO
