USE GLP1_DW;
GO
--------------------------------1. adverse_events
DROP TABLE IF EXISTS bronze.adverse_events;
GO
CREATE TABLE bronze.adverse_events (
    safetyreportid                NVARCHAR(MAX),
    generic_name                  NVARCHAR(MAX),
    brand_queried                 NVARCHAR(MAX),
    receive_date                  NVARCHAR(MAX),
    country                       NVARCHAR(MAX),
    serious                       NVARCHAR(MAX),
    seriousness_death             NVARCHAR(MAX),
    seriousness_lifethreatening   NVARCHAR(MAX),
    seriousness_hospitalization   NVARCHAR(MAX),
    seriousness_disabling         NVARCHAR(MAX),
    patient_age                   NVARCHAR(MAX),
    patient_age_unit              NVARCHAR(MAX),
    patient_sex                   NVARCHAR(MAX),
    patient_weight_kg             NVARCHAR(MAX),
    reaction                      NVARCHAR(MAX),
    reaction_outcome              NVARCHAR(MAX)
);
GO
BULK INSERT bronze.adverse_events
FROM 'C:\Users\rahma\OneDrive\المستندات\GitHub\Graduation-Project\Raw Data\adverse_events.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    ROWTERMINATOR = '0x0d0a',
    FIELDTERMINATOR = ',',
    CODEPAGE = '65001',
    TABLOCK
);
GO
--------------------------------2. drugs_overview
DROP TABLE IF EXISTS bronze.drugs_overview;
GO
CREATE TABLE bronze.drugs_overview (
    generic_name              NVARCHAR(MAX),
    brand_names               NVARCHAR(MAX),
    manufacturer              NVARCHAR(MAX),
    indication                NVARCHAR(MAX),
    fda_first_approval_date   NVARCHAR(MAX),
    is_investigational        NVARCHAR(MAX),
    drug_class                NVARCHAR(MAX)
);
GO
BULK INSERT bronze.drugs_overview
FROM 'C:\Users\rahma\OneDrive\المستندات\GitHub\Graduation-Project\Raw Data\drugs_overview.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    ROWTERMINATOR = '0x0d0a',
    FIELDTERMINATOR = ',',
    CODEPAGE = '65001',
    TABLOCK
);
GO
--------------------------------3. clinical_trials
DROP TABLE IF EXISTS bronze.clinical_trials;
GO
CREATE TABLE bronze.clinical_trials (
    drug_query        NVARCHAR(MAX),
    nct_id            NVARCHAR(MAX),
    brief_title       NVARCHAR(MAX),
    overall_status    NVARCHAR(MAX),
    start_date        NVARCHAR(MAX),
    completion_date   NVARCHAR(MAX),
    phase             NVARCHAR(MAX),
    study_type        NVARCHAR(MAX),
    enrollment        NVARCHAR(MAX),
    conditions        NVARCHAR(MAX),
    lead_sponsor      NVARCHAR(MAX)
);
GO
BULK INSERT bronze.clinical_trials
FROM 'C:\Users\rahma\OneDrive\المستندات\GitHub\Graduation-Project\Raw Data\clinical_trials.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    ROWTERMINATOR = '0x0d0a',
    FIELDTERMINATOR = ',',
    CODEPAGE = '65001',
    TABLOCK
);
GO
--------------------------------4. search_trends
DROP TABLE IF EXISTS bronze.search_trends;
GO
CREATE TABLE bronze.search_trends (
    [date]            NVARCHAR(MAX),
    geo               NVARCHAR(MAX),
    term              NVARCHAR(MAX),
    search_interest   NVARCHAR(MAX)
);
GO
BULK INSERT bronze.search_trends
FROM 'C:\Users\rahma\OneDrive\المستندات\GitHub\Graduation-Project\Raw Data\search_trends.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    ROWTERMINATOR = '0x0d0a',
    FIELDTERMINATOR = ',',
    CODEPAGE = '65001',
    TABLOCK
);
GO
--------------------------------5. stock_prices
DROP TABLE IF EXISTS bronze.stock_prices;
GO
CREATE TABLE bronze.stock_prices (
    [date]      NVARCHAR(MAX),
    ticker      NVARCHAR(MAX),
    company     NVARCHAR(MAX),
    [open]      NVARCHAR(MAX),
    high        NVARCHAR(MAX),
    low         NVARCHAR(MAX),
    [close]     NVARCHAR(MAX),
    adj_close   NVARCHAR(MAX),
    volume      NVARCHAR(MAX)
);
GO
BULK INSERT bronze.stock_prices
FROM 'C:\Users\rahma\OneDrive\المستندات\GitHub\Graduation-Project\Raw Data\stock_prices.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    ROWTERMINATOR = '0x0d0a',
    FIELDTERMINATOR = ',',
    CODEPAGE = '65001',
    TABLOCK
);
GO
--------------------------------VALIDATION (loaded rows must match the CSV files)
SELECT 'adverse_events'         AS [Table], COUNT(*) AS [Loaded_Rows], 149209 AS [Expected_Rows] FROM bronze.adverse_events
UNION ALL
SELECT 'drugs_overview'         AS [Table], COUNT(*), 10    FROM bronze.drugs_overview
UNION ALL
SELECT 'clinical_trials'        AS [Table], COUNT(*), 1953  FROM bronze.clinical_trials
UNION ALL
SELECT 'search_trends'          AS [Table], COUNT(*), 3500  FROM bronze.search_trends
UNION ALL
SELECT 'stock_prices'           AS [Table], COUNT(*), 4680  FROM bronze.stock_prices;
GO
SELECT TABLE_NAME AS [Table], COUNT(*) AS [Column_Count]
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'bronze'
GROUP BY TABLE_NAME
ORDER BY TABLE_NAME;
-- expected: adverse_events = 16, drugs_overview = 7, clinical_trials = 11, search_trends = 4, stock_prices = 9
GO