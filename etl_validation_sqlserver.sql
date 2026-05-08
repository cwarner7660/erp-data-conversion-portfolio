-- ============================================================
-- ETL VALIDATION & DATA QUALITY ANALYSIS
-- Carol Warner | Data Conversion Specialist Portfolio
-- VERSION: SQL Server (SSMS compatible)
-- ============================================================

USE ERPMigrationPortfolio;
GO

-- ============================================================
-- PHASE 1: PRE-MIGRATION DATA PROFILING
-- ============================================================

-- 1A. Client status audit — identify all unique values
SELECT
    status,
    COUNT(*) AS record_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 1) AS pct_of_total
FROM legacy_clients
GROUP BY status
ORDER BY record_count DESC;

-- 1B. Project billing type audit
SELECT
    billing_type,
    COUNT(*) AS record_count,
    SUM(contract_amount) AS total_contract_value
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
    COUNT(*)                                                   AS total_clients,
    SUM(CASE WHEN client_name     IS NULL THEN 1 ELSE 0 END)  AS missing_name,
    SUM(CASE WHEN billing_address IS NULL THEN 1 ELSE 0 END)  AS missing_address,
    SUM(CASE WHEN city            IS NULL THEN 1 ELSE 0 END)  AS missing_city,
    SUM(CASE WHEN state           IS NULL THEN 1 ELSE 0 END)  AS missing_state,
    SUM(CASE WHEN zip             IS NULL THEN 1 ELSE 0 END)  AS missing_zip,
    SUM(CASE WHEN phone           IS NULL THEN 1 ELSE 0 END)  AS missing_phone
FROM legacy_clients;
GO

-- ============================================================
-- PHASE 2: DATA QUALITY ISSUE IDENTIFICATION
-- ============================================================

-- 2A. CRITICAL: Orphaned projects — no matching client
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

-- 2B. CRITICAL: Orphaned invoices — no matching client or project
SELECT
    i.invoice_id,
    i.client_id,
    i.project_id,
    i.total_amount,
    i.invoice_status,
    CASE
        WHEN c.client_id  IS NULL AND pr.project_id IS NULL THEN 'Missing client AND project'
        WHEN c.client_id  IS NULL                           THEN 'Missing client record'
        WHEN pr.project_id IS NULL                          THEN 'Missing project record'
    END AS issue
FROM legacy_invoices i
LEFT JOIN legacy_clients  c  ON i.client_id  = c.client_id
LEFT JOIN legacy_projects pr ON i.project_id = pr.project_id
WHERE c.client_id IS NULL OR pr.project_id IS NULL;

-- 2C. HIGH: Invoice math errors — total doesn't match invoice + tax
SELECT
    invoice_id,
    project_id,
    client_id,
    invoice_amount,
    tax_amount,
    total_amount                                    AS stored_total,
    ROUND(invoice_amount + tax_amount, 2)           AS calculated_total,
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
WHERE UPPER(invoice_status) IN ('PAID','P')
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

-- 2F. LOW: Draft invoices — confirm migration scope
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
GO

-- ============================================================
-- PHASE 3: DATA CLEANSING — SOURCE-TO-TARGET TRANSFORMATION
-- ============================================================

-- 3A. Standardize client status
SELECT
    client_id,
    client_name,
    status AS legacy_status,
    CASE
        WHEN UPPER(LTRIM(RTRIM(status))) IN ('ACTIVE','A','1') THEN 1
        WHEN UPPER(LTRIM(RTRIM(status))) = 'INACTIVE'          THEN 0
        ELSE NULL
    END AS standardized_is_active
FROM legacy_clients
ORDER BY client_id;

-- 3B. Standardize billing type
SELECT
    project_id,
    billing_type AS legacy_billing_type,
    CASE
        WHEN UPPER(LTRIM(RTRIM(billing_type))) IN
             ('T&M','TM','TIME AND MATERIAL','TIME & MATERIAL') THEN 'TM'
        WHEN UPPER(LTRIM(RTRIM(billing_type))) IN
             ('FIXED','FF','FIXED FEE')                         THEN 'FF'
        WHEN UPPER(LTRIM(RTRIM(billing_type))) = 'MILESTONE'    THEN 'Milestone'
        WHEN UPPER(LTRIM(RTRIM(billing_type))) = 'NTE'          THEN 'NTE'
        ELSE 'REVIEW'
    END AS standardized_billing_type
FROM legacy_projects
ORDER BY project_id;

-- 3C. Standardize invoice status
SELECT
    invoice_id,
    invoice_status AS legacy_status,
    CASE
        WHEN UPPER(LTRIM(RTRIM(invoice_status))) IN ('PAID','P')   THEN 'Paid'
        WHEN UPPER(LTRIM(RTRIM(invoice_status))) IN ('UNPAID','U') THEN 'Unpaid'
        WHEN UPPER(LTRIM(RTRIM(invoice_status))) = 'DRAFT'         THEN 'Draft'
        ELSE 'REVIEW'
    END AS standardized_status
FROM legacy_invoices
ORDER BY invoice_id;
GO

-- ============================================================
-- PHASE 4: LOAD INTO TARGET SYSTEM
-- ============================================================

-- 4A. Load clients
INSERT INTO vp_clients (
    client_id, client_name, billing_address,
    city, state, zip, phone, is_active, created_date
)
SELECT
    client_id,
    LTRIM(RTRIM(client_name)),
    LTRIM(RTRIM(billing_address)),
    LTRIM(RTRIM(city)),
    UPPER(LTRIM(RTRIM(state))),
    LTRIM(RTRIM(zip)),
    phone,
    CASE
        WHEN UPPER(LTRIM(RTRIM(status))) IN ('ACTIVE','A','1') THEN 1
        ELSE 0
    END,
    TRY_CONVERT(DATE, created_date, 101)  -- handles MM/DD/YYYY; nulls bad formats
FROM legacy_clients
WHERE client_id != 'CLI999';

-- 4B. Load projects
INSERT INTO vp_projects (
    project_id, client_id, project_name, billing_type,
    contract_amount, start_date, end_date, is_active, project_manager
)
SELECT
    p.project_id,
    p.client_id,
    LTRIM(RTRIM(p.project_name)),
    CASE
        WHEN UPPER(LTRIM(RTRIM(p.billing_type))) IN
             ('T&M','TM','TIME AND MATERIAL','TIME & MATERIAL') THEN 'TM'
        WHEN UPPER(LTRIM(RTRIM(p.billing_type))) IN
             ('FIXED','FF','FIXED FEE')                         THEN 'FF'
        WHEN UPPER(LTRIM(RTRIM(p.billing_type))) = 'MILESTONE'  THEN 'Milestone'
        ELSE 'NTE'
    END,
    p.contract_amount,
    TRY_CONVERT(DATE, p.start_date, 101),
    TRY_CONVERT(DATE, p.end_date,   101),
    CASE WHEN UPPER(p.project_status) = 'ACTIVE' THEN 1 ELSE 0 END,
    LTRIM(RTRIM(p.project_manager))
FROM legacy_projects p
INNER JOIN legacy_clients c ON p.client_id = c.client_id
WHERE p.project_id != 'PRJ013';

-- 4C. Load invoices
INSERT INTO vp_invoices (
    invoice_id, project_id, client_id, invoice_date,
    invoice_amount, tax_amount, total_amount,
    invoice_status, payment_date, notes
)
SELECT
    i.invoice_id,
    i.project_id,
    i.client_id,
    TRY_CONVERT(DATE, i.invoice_date, 101),
    i.invoice_amount,
    ROUND(i.invoice_amount * 0.075, 2),
    ROUND(i.invoice_amount + (i.invoice_amount * 0.075), 2),
    CASE
        WHEN UPPER(LTRIM(RTRIM(i.invoice_status))) IN ('PAID','P')   THEN 'Paid'
        WHEN UPPER(LTRIM(RTRIM(i.invoice_status))) IN ('UNPAID','U') THEN 'Unpaid'
        ELSE 'Draft'
    END,
    TRY_CONVERT(DATE, i.payment_date, 101),
    i.notes
FROM legacy_invoices i
INNER JOIN legacy_clients  c  ON i.client_id  = c.client_id
INNER JOIN legacy_projects pr ON i.project_id = pr.project_id
WHERE UPPER(LTRIM(RTRIM(i.invoice_status))) != 'DRAFT'
  AND i.invoice_id != 'INV017';
GO

-- ============================================================
-- PHASE 5: POST-MIGRATION RECONCILIATION
-- ============================================================

-- 5A. Record count reconciliation
SELECT 'Clients'  AS entity,
    (SELECT COUNT(*) FROM legacy_clients
     WHERE client_id != 'CLI999')                              AS source_count,
    (SELECT COUNT(*) FROM vp_clients)                          AS target_count,
    (SELECT COUNT(*) FROM legacy_clients WHERE client_id != 'CLI999')
    - (SELECT COUNT(*) FROM vp_clients)                        AS variance
UNION ALL
SELECT 'Projects',
    (SELECT COUNT(*) FROM legacy_projects p
     INNER JOIN legacy_clients c ON p.client_id = c.client_id),
    (SELECT COUNT(*) FROM vp_projects),
    (SELECT COUNT(*) FROM legacy_projects p
     INNER JOIN legacy_clients c ON p.client_id = c.client_id)
    - (SELECT COUNT(*) FROM vp_projects)
UNION ALL
SELECT 'Invoices',
    (SELECT COUNT(*) FROM legacy_invoices i
     INNER JOIN legacy_clients  c  ON i.client_id  = c.client_id
     INNER JOIN legacy_projects pr ON i.project_id = pr.project_id
     WHERE UPPER(LTRIM(RTRIM(i.invoice_status))) != 'DRAFT'
       AND i.invoice_id != 'INV017'),
    (SELECT COUNT(*) FROM vp_invoices),
    (SELECT COUNT(*) FROM legacy_invoices i
     INNER JOIN legacy_clients  c  ON i.client_id  = c.client_id
     INNER JOIN legacy_projects pr ON i.project_id = pr.project_id
     WHERE UPPER(LTRIM(RTRIM(i.invoice_status))) != 'DRAFT'
       AND i.invoice_id != 'INV017')
    - (SELECT COUNT(*) FROM vp_invoices);

-- 5B. Financial reconciliation
SELECT
    'Total invoiced revenue'                                   AS metric,
    ROUND((SELECT SUM(invoice_amount) FROM legacy_invoices
           WHERE UPPER(LTRIM(RTRIM(invoice_status))) != 'DRAFT'
             AND invoice_id != 'INV017'
             AND client_id  != 'CLI999'), 2)                   AS legacy_total,
    ROUND((SELECT SUM(invoice_amount) FROM vp_invoices), 2)    AS vantagepoint_total,
    ROUND((SELECT SUM(invoice_amount) FROM vp_invoices)
        - (SELECT SUM(invoice_amount) FROM legacy_invoices
           WHERE UPPER(LTRIM(RTRIM(invoice_status))) != 'DRAFT'
             AND invoice_id != 'INV017'
             AND client_id  != 'CLI999'), 2)                   AS variance;

-- 5C. AR aging summary in target system
SELECT
    c.client_name,
    COUNT(i.invoice_id)  AS open_invoices,
    SUM(i.total_amount)  AS total_outstanding,
    MIN(i.invoice_date)  AS oldest_invoice,
    MAX(i.invoice_date)  AS newest_invoice
FROM vp_invoices i
INNER JOIN vp_clients c ON i.client_id = c.client_id
WHERE i.invoice_status = 'Unpaid'
GROUP BY c.client_name
ORDER BY total_outstanding DESC;

-- 5D. Billing type distribution
SELECT
    billing_type,
    COUNT(*)             AS project_count,
    SUM(contract_amount) AS total_contract_value
FROM vp_projects
GROUP BY billing_type
ORDER BY project_count DESC;

-- 5E. Active vs inactive clients in target system
SELECT
    CASE WHEN is_active = 1 THEN 'Active' ELSE 'Inactive' END AS client_status,
    COUNT(*) AS client_count
FROM vp_clients
GROUP BY is_active;
GO
