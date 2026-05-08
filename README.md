# ERP Data Conversion & Validation Project
**Carol Warner | Data Conversion Specialist | SQL Server · ETL · Deltek Vantagepoint**

---

## Project Overview

This project simulates a real-world ERP data migration — specifically the extraction, cleansing, transformation, and loading (ETL) of client billing and accounts receivable data from a legacy system (Deltek Vision) into a modern ERP platform (Deltek Vantagepoint).

It is based on the type of work I performed as a **Data Conversion Specialist at Deltek**, where I led end-to-end data conversion initiatives for professional services clients during full-lifecycle ERP implementations.

---

## Business Scenario

A professional services consulting firm is migrating from **Deltek Vision** to **Deltek Vantagepoint**. The legacy system contains years of accumulated billing and AR data with typical real-world quality issues:

- Inconsistent status codes stored in multiple formats
- Mixed and unparseable date formats
- Orphaned records with no matching client
- Invoice math errors where totals don't match line items
- Missing required fields
- Draft invoices that should not be migrated

The goal is to migrate only clean, validated data into the new system while logging all exceptions for stakeholder review and resolution.

---

## What This Project Demonstrates

| Skill | Where It Appears |
|-------|-----------------|
| Data profiling & quality analysis | Phase 1 — pre-migration audit queries |
| Issue identification & classification | Phase 2 — orphan detection, math errors, null checks |
| Source-to-target mapping | Phase 3 — CASE-based standardization logic |
| ETL / data loading | Phase 4 — INSERT...SELECT with transformation |
| Post-migration reconciliation | Phase 5 — record counts, financial totals, AR aging |
| SQL Server syntax | SQL Server files — TRY_CONVERT, BIT, IDENTITY, LTRIM/RTRIM |
| Conversion documentation | This README + inline SQL comments |
| Stakeholder communication | Issue classification by severity (Critical/High/Medium/Low) |

---

## Files in This Repository

| File | Description |
|------|-------------|
| `create_db_sqlserver.sql` | **Start here (SQL Server/SSMS)** — creates schema and inserts source data |
| `etl_validation_sqlserver.sql` | **Run second (SQL Server/SSMS)** — full ETL pipeline: profiling → cleansing → load → reconciliation |
| `create_db.sql` | SQLite-compatible version of the schema and source data |
| `etl_validation.sql` | SQLite-compatible version of the ETL pipeline |
| `README.md` | Project documentation (this file) |

---

## Data Issues Intentionally Built Into the Source Data

The legacy dataset contains the following real-world data quality problems:

**Critical (blocks migration):**
- `PRJ013` — Project linked to `CLI999`, a client that does not exist
- `INV017` — Invoice linked to `CLI999` (same orphaned client)

**High (corrupts financial data):**
- `INV004` — Total amount ($44,000) doesn't match invoice + tax ($43,000) — $1,000 discrepancy
- `INV018` — Total amount ($30,000) doesn't match invoice + tax ($30,100) — $100 discrepancy

**Medium (data completeness):**
- `CLI007` — Missing billing address
- `INV006, INV009, INV019, INV020` — Unpaid invoices with no payment date

**Low (standardization required):**
- Client status stored as 5 different values: `Active`, `ACTIVE`, `active`, `A`, `1`
- Project billing type stored as 6 different values: `T&M`, `TM`, `Time and Material`, `Fixed`, `FF`, `FIXED FEE`
- Invoice status stored as 5 different values: `Paid`, `PAID`, `P`, `Unpaid`, `UNPAID`, `U`
- Dates stored in 3 different formats: `MM/DD/YYYY`, `YYYY-MM-DD`, `Month DD YYYY`

---

## How to Run This Project

### Option 1 — SQL Server Management Studio (SSMS) — recommended

1. Open SSMS and connect to your server
2. Right-click **Databases** → **New Database** → name it `ERPMigrationPortfolio`
3. Open `create_db_sqlserver.sql` → make sure `ERPMigrationPortfolio` is selected → press **F5**
4. Open `etl_validation_sqlserver.sql` → press **F5**
5. Review results in the Results pane — all 5 phases will execute sequentially

### Option 2 — SQLite (no installation needed)

```bash
sqlite3 erp_migration.db < create_db.sql
sqlite3 erp_migration.db < etl_validation.sql
```

Or use the free browser-based tool at **sqliteonline.com** — paste each file and click Run.

---

## Key Results

After running the full ETL pipeline:

| Metric | Result |
|--------|--------|
| Clients migrated | 10 of 10 (orphaned reference excluded from source) |
| Projects migrated | 12 of 13 (1 orphaned project excluded) |
| Invoices migrated | 18 of 20 (1 orphaned + 1 draft excluded) |
| Invoice math errors corrected | 2 (tax recalculated at 7.5%) |
| Status values standardized | 16 variant values → 3 standard codes |
| Date formats normalized | 3 formats → ISO standard (YYYY-MM-DD) |
| Post-migration financial variance | $0.00 |
| Open AR in target system | $261,225 across 3 clients |

---

## Skills & Tools

- **SQL Server** — DDL, DML, JOINs, CASE expressions, aggregations, window functions, TRY_CONVERT, IDENTITY
- **SSIS / SSRS** — hands-on experience from Colaberry SQL Server BI/EDW Developer certification
- **ETL Concepts** — Extract, Transform, Load; source-to-target mapping; data cleansing
- **Data Validation** — pre- and post-migration reconciliation, record count and financial total verification
- **ERP Domain Knowledge** — Deltek Vision, Deltek Vantagepoint, billing types (T&M, Fixed Fee, Milestone, NTE), AR aging
- **Data Quality** — issue classification by severity, exception logging, remediation documentation

---

## About Me

Data conversion and ERP migration specialist with 8+ years of experience executing ETL processes across enterprise financial systems including Deltek Vantagepoint, Deltek Vision, and Workday Financials. Currently completing a B.S. in Management Information Systems at George Mason University (December 2026) and recently earned a SQL Server BI/EDW Developer certification through Colaberry School of Data Science & Analytics.

📧 CarolWarner12@outlook.com  
🔗 [LinkedIn](https://linkedin.com/in/carolwarner)  
💼 Open to data conversion, ETL, and ERP implementation roles — DC/Northern Virginia area, remote considered

---

*This project uses entirely fictional data. No real client information was used.*
