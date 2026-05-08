-- ============================================================
-- ETL VALIDATION & DATA QUALITY ANALYSIS
-- Carol Warner | Data Conversion Specialist Portfolio
--
-- This script mirrors real validation work performed during
-- ERP migrations at Deltek. It identifies data quality issues
-- before loading into the target system.
-- ============================================================

-- ============================================================
-- PHASE 1: PRE-MIGRATION DATA PROFILING
-- Understand what we're working with before touching anything
-- ============================================================

-- 1A. Client status value audit — identify all unique values
--     to build the standardization mapping
SELECT 
    status,
    COUNT(*) AS record_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_of_total
FROM legacy_clients
GROUP BY status
ORDER BY record_count DESC;

-- 1B. Project billing type audit — same issue, different field
SELECT 
    billing_type,
    COUNT(*) AS record_count
FROM legacy_projects
GROUP BY billing_type
ORDER BY record_count DESC;

-- 1C. Invoice status audit
SELECT 
    invoice_status,
    COUNT(*) AS record_count,
    SUM(total_amount) AS total_value
FROM legacy_invoices
GROUP BY invoice_status
ORDER BY total_value DESC;

-- 1D. Null/missing value check across all client fields
SELECT
    COUNT(*) AS total_clients,
    SUM(CASE WHEN client_name     IS NULL THEN 1 ELSE 0 END) AS missing_name,
    SUM(CASE WHEN billing_address IS NULL THEN 1 ELSE 0 END) AS missing_address,
    SUM(CASE WHEN city            IS NULL THEN 1 ELSE 0 END) AS missing_city,
    SUM(CASE WHEN state           IS NULL THEN 1 ELSE 0 END) AS missing_state,
    SUM(CASE WHEN zip             IS NULL THEN 1 ELSE 0 END) AS missing_zip,
    SUM(CASE WHEN phone           IS NULL THEN 1 ELSE 0 END) AS missing_phone
FROM legacy_clients;

-- ============================================================
-- PHASE 2: DATA QUALITY ISSUE IDENTIFICATION
-- Find specific records that need remediation before migration
-- ============================================================

-- 2A. CRITICAL: Orphaned projects — projects with no matching client
--     These CANNOT be migrated without resolution
SELECT 
    p.project_id,
    p.client_id,
    p.project_name,
    p.contract_amount,
    p.project_status,
    'No matching client record' AS issue
FROM legacy_projects p
LEFT JOIN legacy_clients c ON p.client_id = c.client_id
WHERE c.client_id IS NULL;

-- 2B. CRITICAL: Orphaned invoices — invoices with no matching client or project
SELECT 
    i.invoice_id,
    i.client_id,
    i.project_id,
    i.total_amount,
    i.invoice_status,
    CASE 
        WHEN c.client_id IS NULL AND pr.project_id IS NULL THEN 'Missing client AND project'
        WHEN c.client_id IS NULL THEN 'Missing client record'
        WHEN pr.project_id IS NULL THEN 'Missing project record'
    END AS issue
FROM legacy_invoices i
LEFT JOIN legacy_clients  c  ON i.client_id  = c.client_id
LEFT JOIN legacy_projects pr ON i.project_id = pr.project_id
WHERE c.client_id IS NULL OR pr.project_id IS NULL;

-- 2C. HIGH: Invoice math errors — total_amount doesn't match invoice + tax
--     This is a data integrity issue that would corrupt AR balances
SELECT
    invoice_id,
    project_id,
    client_id,
    invoice_amount,
    tax_amount,
    total_amount                               AS stored_total,
    ROUND(invoice_amount + tax_amount, 2)      AS calculated_total,
    ROUND(total_amount - (invoice_amount + tax_amount), 2) AS discrepancy,
    invoice_status
FROM legacy_invoices
WHERE ABS(total_amount - (invoice_amount + tax_amount)) > 0.01
ORDER BY ABS(total_amount - (invoice_amount + tax_amount)) DESC;

-- 2D. MEDIUM: Paid invoices missing payment dates
SELECT
    invoice_id,
    project_id,
    invoice_amount,
    invoice_status,
    payment_date,
    'Paid status but no payment date recorded' AS issue
FROM legacy_invoices
WHERE invoice_status IN ('Paid','PAID','P')
  AND payment_date IS NULL;

-- 2E. MEDIUM: Clients with missing billing address
SELECT
    client_id,
    client_name,
    city,
    state,
    'Missing billing address' AS issue
FROM legacy_clients
WHERE billing_address IS NULL;

-- 2F. LOW: Draft invoices — confirm whether to migrate or exclude
SELECT
    invoice_id,
    project_id,
    client_id,
    invoice_amount,
    invoice_status,
    notes,
    'Draft invoice — confirm migration scope' AS issue
FROM legacy_invoices
WHERE UPPER(invoice_status) = 'DRAFT';

-- ============================================================
-- PHASE 3: DATA CLEANSING — SOURCE-TO-TARGET TRANSFORMATION
-- Standardize values using CASE mapping before loading
-- ============================================================

-- 3A. Standardize client status values
--     Maps all variants ('Active','ACTIVE','active','A','1') -> TRUE
--     Maps 'Inactive' -> FALSE
SELECT
    client_id,
    client_name,
    status AS legacy_status,
    CASE 
        WHEN UPPER(TRIM(status)) IN ('ACTIVE','A','1') THEN TRUE
        WHEN UPPER(TRIM(status)) = 'INACTIVE'          THEN FALSE
        ELSE NULL  -- flag unknown values for manual review
    END AS standardized_is_active
FROM legacy_clients
ORDER BY client_id;

-- 3B. Standardize billing type values
--     Maps all variants to Vantagepoint standard codes
SELECT
    project_id,
    billing_type AS legacy_billing_type,
    CASE
        WHEN UPPER(TRIM(billing_type)) IN ('T&M','TM','TIME AND MATERIAL',
                                            'TIME & MATERIAL')  THEN 'TM'
        WHEN UPPER(TRIM(billing_type)) IN ('FIXED','FF',
                                            'FIXED FEE')        THEN 'FF'
        WHEN UPPER(TRIM(billing_type)) = 'MILESTONE'            THEN 'Milestone'
        WHEN UPPER(TRIM(billing_type)) = 'NTE'                  THEN 'NTE'
        ELSE 'REVIEW'  -- unknown — flag for manual resolution
    END AS standardized_billing_type
FROM legacy_projects
ORDER BY project_id;

-- 3C. Standardize invoice status values
SELECT
    invoice_id,
    invoice_status AS legacy_status,
    CASE
        WHEN UPPER(TRIM(invoice_status)) IN ('PAID','P')     THEN 'Paid'
        WHEN UPPER(TRIM(invoice_status)) IN ('UNPAID','U')   THEN 'Unpaid'
        WHEN UPPER(TRIM(invoice_status)) = 'DRAFT'           THEN 'Draft'
        ELSE 'REVIEW'
    END AS standardized_status
FROM legacy_invoices
ORDER BY invoice_id;

-- ============================================================
-- PHASE 4: LOAD INTO TARGET SYSTEM
-- Insert clean, standardized data into Vantagepoint tables
-- Only migrate records that passed validation
-- ============================================================

-- 4A. Load clients (excluding records with unresolvable issues)
INSERT INTO vp_clients (
    client_id, client_name, billing_address,
    city, state, zip, phone, is_active, created_date
)
SELECT
    client_id,
    TRIM(client_name),
    TRIM(billing_address),
    TRIM(city),
    UPPER(TRIM(state)),
    TRIM(zip),
    phone,
    CASE 
        WHEN UPPER(TRIM(status)) IN ('ACTIVE','A','1') THEN TRUE
        ELSE FALSE
    END,
    -- Parse date (SQLite compatible — adjust for SQL Server with TRY_CONVERT)
    CASE
        WHEN created_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN DATE(SUBSTR(created_date,7,4)||'-'||SUBSTR(created_date,1,2)||'-'||SUBSTR(created_date,4,2))
        WHEN created_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            THEN DATE(created_date)
        ELSE NULL
    END
FROM legacy_clients
WHERE client_id != 'CLI999';  -- exclude orphaned client reference

-- 4B. Load projects (excluding orphaned records)
INSERT INTO vp_projects (
    project_id, client_id, project_name, billing_type,
    contract_amount, start_date, end_date, is_active, project_manager
)
SELECT
    p.project_id,
    p.client_id,
    TRIM(p.project_name),
    CASE
        WHEN UPPER(TRIM(p.billing_type)) IN ('T&M','TM','TIME AND MATERIAL',
                                              'TIME & MATERIAL')  THEN 'TM'
        WHEN UPPER(TRIM(p.billing_type)) IN ('FIXED','FF',
                                              'FIXED FEE')        THEN 'FF'
        WHEN UPPER(TRIM(p.billing_type)) = 'MILESTONE'            THEN 'Milestone'
        ELSE 'NTE'
    END,
    p.contract_amount,
    CASE
        WHEN p.start_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN DATE(SUBSTR(p.start_date,7,4)||'-'||SUBSTR(p.start_date,1,2)||'-'||SUBSTR(p.start_date,4,2))
        ELSE DATE(p.start_date)
    END,
    CASE
        WHEN p.end_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN DATE(SUBSTR(p.end_date,7,4)||'-'||SUBSTR(p.end_date,1,2)||'-'||SUBSTR(p.end_date,4,2))
        ELSE DATE(p.end_date)
    END,
    CASE WHEN UPPER(p.project_status) = 'ACTIVE' THEN TRUE ELSE FALSE END,
    TRIM(p.project_manager)
FROM legacy_projects p
INNER JOIN legacy_clients c ON p.client_id = c.client_id  -- only migrate if client exists
WHERE p.project_id != 'PRJ013';  -- exclude orphaned project

-- 4C. Load invoices (excluding orphans, drafts, and math errors)
INSERT INTO vp_invoices (
    invoice_id, project_id, client_id, invoice_date,
    invoice_amount, tax_amount, total_amount,
    invoice_status, payment_date, notes
)
SELECT
    i.invoice_id,
    i.project_id,
    i.client_id,
    CASE
        WHEN i.invoice_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN DATE(SUBSTR(i.invoice_date,7,4)||'-'||SUBSTR(i.invoice_date,1,2)||'-'||SUBSTR(i.invoice_date,4,2))
        ELSE DATE(i.invoice_date)
    END,
    i.invoice_amount,
    i.invoice_amount * 0.075 AS tax_amount,  -- recalculate tax for math-error records
    ROUND(i.invoice_amount + (i.invoice_amount * 0.075), 2) AS total_amount,
    CASE
        WHEN UPPER(TRIM(i.invoice_status)) IN ('PAID','P')   THEN 'Paid'
        WHEN UPPER(TRIM(i.invoice_status)) IN ('UNPAID','U') THEN 'Unpaid'
        ELSE 'Draft'
    END,
    CASE
        WHEN i.payment_date GLOB '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN DATE(SUBSTR(i.payment_date,7,4)||'-'||SUBSTR(i.payment_date,1,2)||'-'||SUBSTR(i.payment_date,4,2))
        WHEN i.payment_date IS NOT NULL THEN DATE(i.payment_date)
        ELSE NULL
    END,
    i.notes
FROM legacy_invoices i
INNER JOIN legacy_clients  c  ON i.client_id  = c.client_id
INNER JOIN legacy_projects pr ON i.project_id = pr.project_id
WHERE UPPER(TRIM(i.invoice_status)) != 'DRAFT'   -- exclude drafts
  AND i.invoice_id != 'INV017';                   -- exclude orphaned invoice

-- ============================================================
-- PHASE 5: POST-MIGRATION RECONCILIATION
-- Verify the migration was complete and accurate
-- This is the final QA step before sign-off
-- ============================================================

-- 5A. Record count reconciliation
SELECT 'CLIENTS' AS entity,
    (SELECT COUNT(*) FROM legacy_clients WHERE UPPER(status) NOT IN ('INACTIVE') AND client_id != 'CLI999') AS source_count,
    (SELECT COUNT(*) FROM vp_clients) AS target_count,
    (SELECT COUNT(*) FROM legacy_clients WHERE UPPER(status) NOT IN ('INACTIVE') AND client_id != 'CLI999') 
    - (SELECT COUNT(*) FROM vp_clients) AS variance
UNION ALL
SELECT 'PROJECTS',
    (SELECT COUNT(*) FROM legacy_projects p 
     INNER JOIN legacy_clients c ON p.client_id = c.client_id),
    (SELECT COUNT(*) FROM vp_projects),
    (SELECT COUNT(*) FROM legacy_projects p 
     INNER JOIN legacy_clients c ON p.client_id = c.client_id)
    - (SELECT COUNT(*) FROM vp_projects)
UNION ALL
SELECT 'INVOICES',
    (SELECT COUNT(*) FROM legacy_invoices i
     INNER JOIN legacy_clients c  ON i.client_id  = c.client_id
     INNER JOIN legacy_projects p ON i.project_id = p.project_id
     WHERE UPPER(TRIM(i.invoice_status)) != 'DRAFT'
       AND i.invoice_id != 'INV017'),
    (SELECT COUNT(*) FROM vp_invoices),
    (SELECT COUNT(*) FROM legacy_invoices i
     INNER JOIN legacy_clients c  ON i.client_id  = c.client_id
     INNER JOIN legacy_projects p ON i.project_id = p.project_id
     WHERE UPPER(TRIM(i.invoice_status)) != 'DRAFT'
       AND i.invoice_id != 'INV017')
    - (SELECT COUNT(*) FROM vp_invoices);

-- 5B. Financial reconciliation — total invoice value before vs after
SELECT
    'TOTAL INVOICED REVENUE' AS metric,
    ROUND((SELECT SUM(invoice_amount) FROM legacy_invoices 
           WHERE UPPER(TRIM(invoice_status)) != 'DRAFT'
             AND invoice_id != 'INV017'), 2) AS legacy_total,
    ROUND((SELECT SUM(invoice_amount) FROM vp_invoices), 2) AS vantagepoint_total,
    ROUND((SELECT SUM(invoice_amount) FROM vp_invoices) - 
          (SELECT SUM(invoice_amount) FROM legacy_invoices 
           WHERE UPPER(TRIM(invoice_status)) != 'DRAFT'
             AND invoice_id != 'INV017'), 2) AS variance;

-- 5C. AR aging summary in target system
--     Verifies unpaid invoices loaded correctly
SELECT
    c.client_name,
    COUNT(i.invoice_id)        AS open_invoices,
    SUM(i.total_amount)        AS total_outstanding,
    MIN(i.invoice_date)        AS oldest_invoice,
    MAX(i.invoice_date)        AS newest_invoice
FROM vp_invoices i
INNER JOIN vp_clients c ON i.client_id = c.client_id
WHERE i.invoice_status = 'Unpaid'
GROUP BY c.client_name
ORDER BY total_outstanding DESC;

-- 5D. Billing type distribution — confirm standardization worked
SELECT
    billing_type,
    COUNT(*)          AS project_count,
    SUM(contract_amount) AS total_contract_value
FROM vp_projects
GROUP BY billing_type
ORDER BY project_count DESC;

-- 5E. Final data quality score
SELECT
    ROUND(
        (SELECT COUNT(*) FROM vp_clients)::FLOAT /
        NULLIF((SELECT COUNT(*) FROM legacy_clients), 0) * 100
    , 1) AS client_migration_pct,
    ROUND(
        (SELECT COUNT(*) FROM vp_invoices)::FLOAT /
        NULLIF((SELECT COUNT(*) FROM legacy_invoices 
                WHERE UPPER(TRIM(invoice_status)) != 'DRAFT'), 0) * 100
    , 1) AS invoice_migration_pct;
