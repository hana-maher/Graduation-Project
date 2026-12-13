SET QUOTED_IDENTIFIER ON;
GO
USE GLP1_DW;
GO
------A) bronze.adverse_events   (grain: one row per report x reaction)
------1. Duplicate grain (report + drug + reaction)
SELECT
    'adverse_events' AS [Table],
    'Duplicate Grain (report + drug + reaction)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT safetyreportid, generic_name, reaction
    FROM bronze.adverse_events
    GROUP BY safetyreportid, generic_name, reaction
    HAVING COUNT(*) > 1
) D;
GO
------2. Missing Report ID
SELECT
    'adverse_events' AS [Table],
    'Missing safetyreportid' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE safetyreportid IS NULL
   OR TRIM(safetyreportid) = '';
GO
------3. Invalid Receive Date
SELECT
    'adverse_events' AS [Table],
    'Invalid Receive Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRY_CONVERT(date, receive_date) IS NULL;
GO
------4. Missing Patient Age
SELECT
    'adverse_events' AS [Table],
    'Missing Patient Age' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE patient_age IS NULL
   OR TRIM(patient_age) = '';
GO
------5. Patient Age = 0 (possible placeholder)
SELECT
    'adverse_events' AS [Table],
    'Patient Age = 0' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRY_CAST(NULLIF(TRIM(patient_age), '') AS FLOAT) = 0;
GO
------6. Age Out Of Range (<0 or >110)
SELECT
    'adverse_events' AS [Table],
    'Age Out Of Range (<0 or >110)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRY_CAST(NULLIF(TRIM(patient_age), '') AS FLOAT) < 0
   OR TRY_CAST(NULLIF(TRIM(patient_age), '') AS FLOAT) > 110;
GO
------7. Age Unit Not Year (Unknown / Decade)
SELECT
    'adverse_events' AS [Table],
    'Age Unit Not Year' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE patient_age_unit IS NULL
   OR TRIM(patient_age_unit) <> 'Year';
GO
------8. Missing Patient Weight
SELECT
    'adverse_events' AS [Table],
    'Missing Patient Weight' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE patient_weight_kg IS NULL
   OR TRIM(patient_weight_kg) = '';
GO
------9. Implausible Weight (<=0 or >300 kg)
SELECT
    'adverse_events' AS [Table],
    'Implausible Weight (<=0 or >300 kg)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRY_CAST(NULLIF(TRIM(patient_weight_kg), '') AS FLOAT) <= 0
   OR TRY_CAST(NULLIF(TRIM(patient_weight_kg), '') AS FLOAT) > 300;
GO
------10. Unknown / Missing Sex
SELECT
    'adverse_events' AS [Table],
    'Unknown or Missing Sex' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE patient_sex IS NULL
   OR TRIM(patient_sex) = ''
   OR TRIM(patient_sex) = 'Unknown';
GO
------11. Unknown / Missing Country
SELECT
    'adverse_events' AS [Table],
    'Unknown or Missing Country (UNK)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE country IS NULL
   OR TRIM(country) = ''
   OR TRIM(country) = 'UNK';
GO
------12. Missing Reaction
SELECT
    'adverse_events' AS [Table],
    'Missing Reaction' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE reaction IS NULL
   OR TRIM(reaction) = '';
GO
------13. Unknown Reaction Outcome
SELECT
    'adverse_events' AS [Table],
    'Unknown or Missing Reaction Outcome' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE reaction_outcome IS NULL
   OR TRIM(reaction_outcome) = ''
   OR TRIM(reaction_outcome) = 'Unknown';
GO
------14. Invalid Boolean Flags (not True/False)
SELECT
    'adverse_events' AS [Table],
    'Invalid Boolean Flags' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE COALESCE(TRIM(serious), '')                      NOT IN ('True','False')
   OR COALESCE(TRIM(seriousness_death), '')            NOT IN ('True','False')
   OR COALESCE(TRIM(seriousness_lifethreatening), '')  NOT IN ('True','False')
   OR COALESCE(TRIM(seriousness_hospitalization), '')  NOT IN ('True','False')
   OR COALESCE(TRIM(seriousness_disabling), '')        NOT IN ('True','False');
GO
------15. serious = False but a seriousness flag = True
SELECT
    'adverse_events' AS [Table],
    'Not Serious But Has Seriousness Flag' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRIM(serious) = 'False'
  AND (   TRIM(seriousness_death) = 'True'
       OR TRIM(seriousness_lifethreatening) = 'True'
       OR TRIM(seriousness_hospitalization) = 'True'
       OR TRIM(seriousness_disabling) = 'True');
GO
------16. Fatal outcome without death flag
SELECT
    'adverse_events' AS [Table],
    'Fatal Outcome Without Death Flag' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events
WHERE TRIM(reaction_outcome) = 'Fatal'
  AND TRIM(seriousness_death) <> 'True';
GO
------17. Brand mapped to more than one generic
SELECT
    'adverse_events' AS [Table],
    'Brand Mapped To Multiple Generics' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT brand_queried
    FROM bronze.adverse_events
    GROUP BY brand_queried
    HAVING COUNT(DISTINCT generic_name) > 1
) X;
GO
------  B) bronze.drugs_overview   (drug master: one row per generic, brands in one cell)
------18. Duplicate generic_name
SELECT
    'drugs_overview' AS [Table],
    'Duplicate generic_name' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT TRIM(generic_name) AS generic_name
    FROM bronze.drugs_overview
    GROUP BY TRIM(generic_name)
    HAVING COUNT(*) > 1
) D;
GO
------19. Missing Brand Names (expected: investigational drugs)
SELECT
    'drugs_overview' AS [Table],
    'Missing Brand Names' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.drugs_overview
WHERE brand_names IS NULL
   OR TRIM(brand_names) = '';
GO
------20. Missing FDA First Approval Date (expected: investigational drugs)
SELECT
    'drugs_overview' AS [Table],
    'Missing FDA First Approval Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.drugs_overview
WHERE fda_first_approval_date IS NULL
   OR TRIM(fda_first_approval_date) = '';
GO
------21. Invalid FDA First Approval Date (present but unparsable)
SELECT
    'drugs_overview' AS [Table],
    'Invalid FDA First Approval Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.drugs_overview
WHERE fda_first_approval_date IS NOT NULL
  AND TRIM(fda_first_approval_date) <> ''
  AND TRY_CONVERT(date, NULLIF(TRIM(fda_first_approval_date), '')) IS NULL;
GO
------22. Invalid is_investigational (not True/False)
SELECT
    'drugs_overview' AS [Table],
    'Invalid is_investigational' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.drugs_overview
WHERE COALESCE(TRIM(is_investigational), '') NOT IN ('True','False');
GO
------23. Investigational flag inconsistent with approval date
SELECT
    'drugs_overview' AS [Table],
    'Investigational Flag vs Approval Date Mismatch' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.drugs_overview
WHERE (TRIM(is_investigational) = 'True'  AND TRY_CONVERT(date, NULLIF(TRIM(fda_first_approval_date), '')) IS NOT NULL)
   OR (TRIM(is_investigational) = 'False' AND TRY_CONVERT(date, NULLIF(TRIM(fda_first_approval_date), '')) IS NULL);
GO
------24. Brand listed under more than one generic
SELECT
    'drugs_overview' AS [Table],
    'Brand Under Multiple Generics' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT UPPER(TRIM(b.value)) AS brand
    FROM bronze.drugs_overview o
    CROSS APPLY STRING_SPLIT(o.brand_names, ';') b
    WHERE TRIM(b.value) <> ''
    GROUP BY UPPER(TRIM(b.value))
    HAVING COUNT(*) > 1
) X;
GO
------25. adverse_events: generic not in drugs_overview
SELECT
    'adverse_events' AS [Table],
    'Generic Not In drugs_overview' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events a
WHERE TRIM(a.generic_name) NOT IN (SELECT TRIM(generic_name) FROM bronze.drugs_overview);
GO
------26. adverse_events: brand missing from drugs_overview, or brand mapped to a different generic
SELECT
    'adverse_events' AS [Table],
    'Brand/Generic Not Matching drugs_overview' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.adverse_events a
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.drugs_overview o
    WHERE TRIM(o.generic_name) = TRIM(a.generic_name)
      AND ';' + REPLACE(UPPER(o.brand_names), '; ', ';') + ';' LIKE '%;' + UPPER(TRIM(a.brand_queried)) + ';%'
);
GO
------27. search_trends: term that is not a brand name (class-level term, e.g. GLP-1)
SELECT
    'search_trends' AS [Table],
    'Term Is Not A Brand (class-level)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count],
    STUFF((
        SELECT DISTINCT ', ' + TRIM(t.term)
        FROM bronze.search_trends t
        WHERE UPPER(TRIM(t.term)) NOT IN (
            SELECT UPPER(TRIM(b.value))
            FROM bronze.drugs_overview o
            CROSS APPLY STRING_SPLIT(o.brand_names, ';') b
            WHERE TRIM(b.value) <> '')
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 2, '') AS [Terms]
FROM bronze.search_trends s
WHERE UPPER(TRIM(s.term)) NOT IN (
    SELECT UPPER(TRIM(b.value))
    FROM bronze.drugs_overview o
    CROSS APPLY STRING_SPLIT(o.brand_names, ';') b
    WHERE TRIM(b.value) <> '');
GO
------ C) bronze.clinical_trials   (grain: one row per trial)
------28. Duplicate NCT ID
SELECT
    'clinical_trials' AS [Table],
    'Duplicate nct_id' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT TRIM(nct_id) AS nct_id
    FROM bronze.clinical_trials
    GROUP BY TRIM(nct_id)
    HAVING COUNT(*) > 1
) D;
GO
------29. Missing Start Date
SELECT
    'clinical_trials' AS [Table],
    'Missing Start Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE start_date IS NULL
   OR TRIM(start_date) = '';
GO
------30. Missing Completion Date
SELECT
    'clinical_trials' AS [Table],
    'Missing Completion Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE completion_date IS NULL
   OR TRIM(completion_date) = '';
GO
------31. Invalid Start / Completion Date (present but unparsable)
SELECT
    'clinical_trials' AS [Table],
    'Invalid Start or Completion Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE (start_date IS NOT NULL AND TRIM(start_date) <> '' AND TRY_CONVERT(date, NULLIF(TRIM(start_date), '')) IS NULL)
   OR (completion_date IS NOT NULL AND TRIM(completion_date) <> '' AND TRY_CONVERT(date, NULLIF(TRIM(completion_date), '')) IS NULL);
GO
------32. Completion Before Start
SELECT
    'clinical_trials' AS [Table],
    'Completion Date Before Start Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRY_CONVERT(date, NULLIF(TRIM(completion_date), '')) < TRY_CONVERT(date, NULLIF(TRIM(start_date), ''));
GO
------33. COMPLETED without Completion Date
SELECT
    'clinical_trials' AS [Table],
    'COMPLETED Without Completion Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRIM(overall_status) = 'COMPLETED'
  AND (completion_date IS NULL OR TRIM(completion_date) = '');
GO
------34. Missing Phase (blank)
SELECT
    'clinical_trials' AS [Table],
    'Missing Phase (blank)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE phase IS NULL
   OR TRIM(phase) = '';
GO
------35. Phase = 'NA' (Not Applicable, a real value, not a missing one)
SELECT
    'clinical_trials' AS [Table],
    'Phase = NA (Not Applicable)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRIM(phase) = 'NA';
GO
------36. Multi-Value Phase (e.g. PHASE1, PHASE2)
SELECT
    'clinical_trials' AS [Table],
    'Multi-Value Phase' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE phase LIKE '%,%';
GO
------37. Multi-Value Conditions (separated by ;)
SELECT
    'clinical_trials' AS [Table],
    'Multi-Value Conditions' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE conditions LIKE '%;%';
GO
------38. Enrollment = 0 (or negative)
SELECT
    'clinical_trials' AS [Table],
    'Enrollment <= 0' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRY_CAST(NULLIF(TRIM(enrollment), '') AS FLOAT) <= 0;
GO
------39. Extreme Enrollment (>1,000,000)
SELECT
    'clinical_trials' AS [Table],
    'Extreme Enrollment (>1,000,000)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRY_CAST(NULLIF(TRIM(enrollment), '') AS FLOAT) > 1000000;
GO
------40. Missing Sponsor or Conditions
SELECT
    'clinical_trials' AS [Table],
    'Missing Sponsor or Conditions' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE lead_sponsor IS NULL OR TRIM(lead_sponsor) = ''
   OR conditions   IS NULL OR TRIM(conditions) = '';
GO
------41. Drug not present in drugs_overview
SELECT
    'clinical_trials' AS [Table],
    'Drug Not In drugs_overview' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.clinical_trials
WHERE TRIM(drug_query) NOT IN (SELECT TRIM(generic_name) FROM bronze.drugs_overview);
GO
------  D) bronze.search_trends   (grain: month x geo x term)
------42. Duplicate (date, geo, term)
SELECT
    'search_trends' AS [Table],
    'Duplicate Date + Geo + Term' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT [date], geo, term
    FROM bronze.search_trends
    GROUP BY [date], geo, term
    HAVING COUNT(*) > 1
) D;
GO
------43. Invalid Date
SELECT
    'search_trends' AS [Table],
    'Invalid Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.search_trends
WHERE TRY_CONVERT(date, [date]) IS NULL;
GO
------44. Search Interest Out Of Range (0..100)
SELECT
    'search_trends' AS [Table],
    'Search Interest Out Of Range (0..100)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.search_trends
WHERE TRY_CAST(search_interest AS FLOAT) IS NULL
   OR TRY_CAST(search_interest AS FLOAT) NOT BETWEEN 0 AND 100;
GO
------45. Zero Search Interest (informational)
SELECT
    'search_trends' AS [Table],
    'Zero Search Interest' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.search_trends
WHERE TRY_CAST(search_interest AS FLOAT) = 0;
GO
------46. Non-Country Geo (WORLD)
SELECT
    'search_trends' AS [Table],
    'Geo Is Not A Country (WORLD)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.search_trends
WHERE TRIM(geo) = 'WORLD';
GO
------  E) bronze.stock_prices   (grain: day x ticker)
------47. Duplicate (date, ticker)
SELECT
    'stock_prices' AS [Table],
    'Duplicate Date + Ticker' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT [date], ticker
    FROM bronze.stock_prices
    GROUP BY [date], ticker
    HAVING COUNT(*) > 1
) D;
GO
------48. Invalid Date
SELECT
    'stock_prices' AS [Table],
    'Invalid Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.stock_prices
WHERE TRY_CONVERT(date, [date]) IS NULL;
GO
------49. Missing / Non-Positive Prices
SELECT
    'stock_prices' AS [Table],
    'Missing or Non-Positive Price' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.stock_prices
WHERE COALESCE(TRY_CAST([open] AS FLOAT), 0)     <= 0
   OR COALESCE(TRY_CAST(high AS FLOAT), 0)       <= 0
   OR COALESCE(TRY_CAST(low AS FLOAT), 0)        <= 0
   OR COALESCE(TRY_CAST([close] AS FLOAT), 0)    <= 0
   OR COALESCE(TRY_CAST(adj_close AS FLOAT), 0)  <= 0;
GO
------50. Inconsistent OHLC (high < low, or open/close outside low..high)
SELECT
    'stock_prices' AS [Table],
    'Inconsistent OHLC' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.stock_prices
WHERE TRY_CAST(high AS FLOAT) < TRY_CAST(low AS FLOAT)
   OR TRY_CAST([open] AS FLOAT)  > TRY_CAST(high AS FLOAT)
   OR TRY_CAST([open] AS FLOAT)  < TRY_CAST(low AS FLOAT)
   OR TRY_CAST([close] AS FLOAT) > TRY_CAST(high AS FLOAT)
   OR TRY_CAST([close] AS FLOAT) < TRY_CAST(low AS FLOAT);
GO
------51. Invalid Volume (<=0)
SELECT
    'stock_prices' AS [Table],
    'Invalid Volume (<=0)' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.stock_prices
WHERE COALESCE(TRY_CAST(volume AS FLOAT), 0) <= 0;
GO
------52. Weekend Dates
SELECT
    'stock_prices' AS [Table],
    'Weekend Trading Date' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM bronze.stock_prices
WHERE DATEDIFF(DAY, '19000106', TRY_CONVERT(date, [date])) % 7 IN (0, 1);
GO
------53. Ticker Mapped To Multiple Companies
SELECT
    'stock_prices' AS [Table],
    'Ticker Mapped To Multiple Companies' AS [Anomaly_Type],
    COUNT(*) AS [Affected_Row_Count]
FROM (
    SELECT ticker
    FROM bronze.stock_prices
    GROUP BY ticker
    HAVING COUNT(DISTINCT company) > 1
) X;
GO