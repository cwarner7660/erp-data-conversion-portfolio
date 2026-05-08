-- ============================================================
-- ERP DATA CONVERSION & VALIDATION PROJECT
-- Carol Warner | Data Conversion Specialist Portfolio
-- 
-- Scenario: Simulated migration of client billing and AR data
-- from a legacy system (Deltek Vision) into a new ERP
-- (Deltek Vantagepoint). Demonstrates ETL concepts, data
-- cleansing, source-to-target mapping, and validation logic.
-- ============================================================

-- ============================================================
-- STEP 1: CREATE SOURCE SYSTEM TABLES (Legacy - Deltek Vision)
-- These represent raw data extracted from the old system
-- ============================================================

CREATE TABLE legacy_clients (
    client_id       VARCHAR(20) PRIMARY KEY,
    client_name     VARCHAR(100),
    billing_address VARCHAR(200),
    city            VARCHAR(50),
    state           VARCHAR(2),
    zip             VARCHAR(10),
    phone           VARCHAR(20),
    status          VARCHAR(20),   -- messy: 'Active','ACTIVE','active','A','1'
    created_date    VARCHAR(20)    -- messy: stored as text, mixed formats
);

CREATE TABLE legacy_projects (
    project_id      VARCHAR(20) PRIMARY KEY,
    client_id       VARCHAR(20),
    project_name    VARCHAR(150),
    billing_type    VARCHAR(30),   -- 'T&M','TM','Time and Material','Fixed','FF','FIXED FEE'
    contract_amount DECIMAL(12,2),
    start_date      VARCHAR(20),   -- mixed date formats
    end_date        VARCHAR(20),
    project_status  VARCHAR(20),
    project_manager VARCHAR(100)
);

CREATE TABLE legacy_invoices (
    invoice_id      VARCHAR(20) PRIMARY KEY,
    project_id      VARCHAR(20),
    client_id       VARCHAR(20),
    invoice_date    VARCHAR(20),   -- mixed formats
    invoice_amount  DECIMAL(12,2),
    tax_amount      DECIMAL(10,2),
    total_amount    DECIMAL(12,2), -- may not match invoice_amount + tax_amount
    invoice_status  VARCHAR(20),   -- 'Paid','PAID','P','Unpaid','UNPAID','U','Draft'
    payment_date    VARCHAR(20),
    notes           TEXT
);

-- ============================================================
-- STEP 2: INSERT MESSY SOURCE DATA
-- Realistic "dirty" data you'd find in a legacy system
-- ============================================================

INSERT INTO legacy_clients VALUES
('CLI001', 'Meridian Consulting LLC',     '1200 K Street NW',          'Washington',   'DC', '20005',    '202-555-0101', 'Active',  '01/15/2018'),
('CLI002', 'Hargrove & Associates',        '4400 Wisconsin Ave',        'Bethesda',     'MD', '20814',    '301-555-0182', 'ACTIVE',  '2019-03-22'),
('CLI003', 'Pacific Rim Engineering',      '8800 Greensboro Dr',        'McLean',       'VA', '22102',    '703-555-0144', 'active',  'March 5 2017'),
('CLI004', 'Thornton Federal Group',       '1000 Wilson Blvd',          'Arlington',    'VA', '22209',    '703-555-0199', 'A',       '07/30/2016'),
('CLI005', 'Capital Strategies Inc',       '750 9th Street NW',         'Washington',   'DC', '20001',    '202-555-0133', '1',       '2020-11-01'),
('CLI006', 'BlueStar Analytics',           '11921 Freedom Dr',          'Reston',       'VA', '20190',    '571-555-0177', 'Inactive','2021-06-14'),
('CLI007', 'Vertex Solutions Group',       NULL,                        'Rockville',    'MD', '20850',    '301-555-0155', 'Active',  '2022-01-09'),  -- missing address
('CLI008', 'Apex Government Services',     '2101 L Street NW Suite 400','Washington',   'DC', '20037',    '202-555-0166', 'ACTIVE',  '2018-08-20'),
('CLI009', 'Lakewood Infrastructure',      '8484 Georgia Ave',          'Silver Spring','MD', '20910',    '301-555-0188', 'active',  '04/12/2019'),
('CLI010', 'Cascade Technology Partners',  '1775 Pennsylvania Ave NW',  'Washington',   'DC', '20006',    '202-555-0122', 'Active',  '2023-02-28');

INSERT INTO legacy_projects VALUES
('PRJ001', 'CLI001', 'Strategic Advisory Services FY2023',    'T&M',             250000.00, '01/01/2023', '12/31/2023', 'Closed',      'James Whitfield'),
('PRJ002', 'CLI002', 'IT Systems Assessment Phase 1',          'Fixed',           175000.00, '2023-03-01', '2023-08-31', 'Closed',      'Sandra Park'),
('PRJ003', 'CLI003', 'Infrastructure Design Support',          'TM',              320000.00, '2023-06-01', '2024-05-31', 'Active',      'Robert Chen'),
('PRJ004', 'CLI004', 'Compliance Review and Reporting',        'FF',               95000.00, '2023-04-15', '2023-10-15', 'Closed',      'Linda Torres'),
('PRJ005', 'CLI005', 'Data Analytics Platform Build',          'Time and Material',410000.00,'2023-07-01', '2024-06-30', 'Active',      'Marcus Johnson'),
('PRJ006', 'CLI006', 'Network Security Audit',                 'FIXED FEE',        60000.00, '2023-02-01', '2023-04-30', 'Closed',      'Angela White'),
('PRJ007', 'CLI007', 'Financial Systems Migration',            'T&M',             290000.00, '2023-09-01', '2024-08-31', 'Active',      'David Kim'),
('PRJ008', 'CLI008', 'Federal Grant Management Support',       'Fixed',           155000.00, '2023-05-01', '2023-11-30', 'Closed',      'Patricia Moore'),
('PRJ009', 'CLI009', 'Environmental Impact Assessment',        'TM',              215000.00, '2023-08-15', '2024-07-31', 'Active',      'Steven Clark'),
('PRJ010', 'CLI010', 'Strategic Communications Plan',          'FF',               45000.00, '2023-10-01', '2024-01-31', 'Closed',      'Rachel Adams'),
('PRJ011', 'CLI001', 'Strategic Advisory Services FY2024',    'T&M',             275000.00, '01/01/2024', '12/31/2024', 'Active',      'James Whitfield'),
('PRJ012', 'CLI003', 'Infrastructure Design Support Phase 2',  'T&M',             180000.00, '2024-06-01', '2025-05-31', 'Active',      'Robert Chen'),
('PRJ013', 'CLI999', 'Orphaned Project - No Client Match',     'Fixed',            50000.00, '2023-01-01', '2023-06-30', 'Closed',      'Unknown');  -- orphaned: CLI999 doesn't exist

INSERT INTO legacy_invoices VALUES
('INV001', 'PRJ001', 'CLI001', '01/31/2023', 25000.00,  1875.00,  26875.00,  'Paid',    '02/28/2023', 'Q1 billing'),
('INV002', 'PRJ001', 'CLI001', '02/28/2023', 22000.00,  1650.00,  23650.00,  'PAID',    '03/25/2023', NULL),
('INV003', 'PRJ002', 'CLI002', '03/31/2023', 35000.00,  0.00,     35000.00,  'Paid',    '04/20/2023', 'Tax exempt client'),
('INV004', 'PRJ003', 'CLI003', '06/30/2023', 40000.00,  3000.00,  44000.00,  'Paid',    '07/15/2023', NULL),   -- total_amount wrong: should be 43000
('INV005', 'PRJ004', 'CLI004', '04/30/2023', 47500.00,  3562.50,  51062.50,  'P',       '05/10/2023', '50% milestone'),
('INV006', 'PRJ005', 'CLI005', '07/31/2023', 55000.00,  4125.00,  59125.00,  'Unpaid',  NULL,         'Disputed - client reviewing'),
('INV007', 'PRJ006', 'CLI006', '02/28/2023', 30000.00,  2250.00,  32250.00,  'PAID',    '03/15/2023', '50% upfront'),
('INV008', 'PRJ006', 'CLI006', '04/30/2023', 30000.00,  2250.00,  32250.00,  'Paid',    '05/20/2023', 'Final payment'),
('INV009', 'PRJ007', 'CLI007', '09/30/2023', 45000.00,  3375.00,  48375.00,  'UNPAID',  NULL,         NULL),
('INV010', 'PRJ008', 'CLI008', '05/31/2023', 77500.00,  0.00,     77500.00,  'Paid',    '06/15/2023', 'Federal - tax exempt'),
('INV011', 'PRJ008', 'CLI008', '11/30/2023', 77500.00,  0.00,     77500.00,  'Paid',    '12/10/2023', 'Final milestone'),
('INV012', 'PRJ009', 'CLI009', '08/31/2023', 30000.00,  2250.00,  32250.00,  'Paid',    '09/20/2023', NULL),
('INV013', 'PRJ010', 'CLI010', '10/31/2023', 22500.00,  1687.50,  24187.50,  'PAID',    '11/15/2023', NULL),
('INV014', 'PRJ010', 'CLI010', '01/31/2024', 22500.00,  1687.50,  24187.50,  'Paid',    '02/10/2024', 'Final'),
('INV015', 'PRJ011', 'CLI001', '01/31/2024', 27500.00,  2062.50,  29562.50,  'Paid',    '02/20/2024', NULL),
('INV016', 'PRJ012', 'CLI003', '06/30/2024', 35000.00,  2625.00,  37625.00,  'Unpaid',  NULL,         'Net 45 - not yet due'),
('INV017', 'PRJ013', 'CLI999', '01/31/2023', 25000.00,  1875.00,  26875.00,  'Paid',    '02/15/2023', 'Orphaned invoice'),  -- orphaned client
('INV018', 'PRJ001', 'CLI001', '03/31/2023', 28000.00,  2100.00,  30000.00,  'Draft',   NULL,         'Draft - not yet issued'),  -- total wrong: should be 30100
('INV019', 'PRJ005', 'CLI005', '08/31/2023', 60000.00,  4500.00,  64500.00,  'UNPAID',  NULL,         NULL),
('INV020', 'PRJ007', 'CLI007', '10/31/2023', 48000.00,  3600.00,  51600.00,  'U',       NULL,         NULL);

-- ============================================================
-- STEP 3: CREATE TARGET SYSTEM TABLES (New - Deltek Vantagepoint)
-- Clean, standardized schema for the new ERP
-- ============================================================

CREATE TABLE vp_clients (
    client_id       VARCHAR(20) PRIMARY KEY,
    client_name     VARCHAR(100) NOT NULL,
    billing_address VARCHAR(200),
    city            VARCHAR(50),
    state           VARCHAR(2),
    zip             VARCHAR(10),
    phone           VARCHAR(20),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_date    DATE,
    migrated_on     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE vp_projects (
    project_id      VARCHAR(20) PRIMARY KEY,
    client_id       VARCHAR(20) NOT NULL,
    project_name    VARCHAR(150) NOT NULL,
    billing_type    VARCHAR(20) NOT NULL,  -- standardized: 'TM', 'FF', 'Milestone', 'NTE'
    contract_amount DECIMAL(12,2),
    start_date      DATE,
    end_date        DATE,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    project_manager VARCHAR(100),
    migrated_on     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE vp_invoices (
    invoice_id      VARCHAR(20) PRIMARY KEY,
    project_id      VARCHAR(20) NOT NULL,
    client_id       VARCHAR(20) NOT NULL,
    invoice_date    DATE NOT NULL,
    invoice_amount  DECIMAL(12,2) NOT NULL,
    tax_amount      DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    total_amount    DECIMAL(12,2) NOT NULL,
    invoice_status  VARCHAR(10) NOT NULL,  -- standardized: 'Paid', 'Unpaid', 'Draft'
    payment_date    DATE,
    notes           TEXT,
    migrated_on     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Conversion log to track issues found during migration
CREATE TABLE conversion_log (
    log_id          SERIAL PRIMARY KEY,
    log_date        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    source_table    VARCHAR(50),
    source_id       VARCHAR(20),
    issue_type      VARCHAR(50),
    issue_detail    TEXT,
    resolution      TEXT,
    resolved        BOOLEAN DEFAULT FALSE
);
