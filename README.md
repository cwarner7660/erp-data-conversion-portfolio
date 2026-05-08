# ERP Data Conversion & Validation Project
**Carol Warner | Data Conversion Specialist | SQL Server · ETL · Deltek Vantagepoint**

---

## Project Overview

This project simulates a real-world ERP data migration — specifically the extraction, cleansing, transformation, and loading (ETL) of client billing and accounts receivable data from a legacy system (Deltek Vision) into a modern ERP platform (Deltek Vantagepoint).

It is based on the type of work I performed as a **Data Conversion Specialist at Deltek**, where I led end-to-end data conversion initiatives for professional services clients during full-lifecycle ERP implementations.

---

## Business Scenario

A professional services consulting firm is migrating from **Deltek Vision** to **Deltek Vantagepoint**. The legacy system contains 10 years of accumulated billing and AR data with typical real-world quality issues:

- Inconsistent status codes across multiple formats
- Mixed and unparseable date formats
- Orphaned records (projects or invoices with no matching client)
- Invoice math errors (totals that don't match line items)
- Missing required fields
- Duplicate or redundant entries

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
| Conversion documentation | This README + inline SQL comments |
| Stakeholder communication | Issue classification by severity (Critical/High/Medium/Low) |

---

## Files in This Repository

| File | Description |
|------|-------------|
| `create_db.sql` | Creates source (legacy) and target (Vantagepoint) schema, inserts realistic dirty source data |
| `etl_validation.sql` | Full ETL pipeline: profiling → issue detection → cleansing → load → reconciliation |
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
- `INV006`, `INV009`, `INV019`, `INV020` — Unpaid invoices with no payment date (expected, but flagged)
- `INV005` — Status stored as `'P'` (non-standard abbreviation)

**Low (standardization required):**
- Client status stored as 5 different values: `Active`, `ACTIVE`, `active`, `A`, `1`
- Project billing type stored as 6 different values: `T&M`, `TM`, `Time and Material`, `Fixed`, `FF`, `FIXED FEE`
- Invoice status stored as 5 different values: `Paid`, `PAID`, `P`, `Unpaid`, `UNPAID`, `U`
- Dates stored in 3 different formats: `MM/DD/YYYY`, `YYYY-MM-DD`, `Month DD YYYY`

---

## How to Run This Project

**Option 1 — SQLite (easiest, no installation needed):**
```bash
sqlite3 erp_migration.db < create_db.sql
sqlite3 erp_migration.db < etl_validation.sql
```

**Option 2 — SQL Server (production environment):**
Minor syntax adjustments needed for SQL Server:
- Replace `SERIAL` with `IDENTITY(1,1)`
- Replace `BOOLEAN` with `BIT`
- Replace `CURRENT_TIMESTAMP` with `GETDATE()`
- Replace `GLOB` date parsing with `TRY_CONVERT(DATE, ...)`
- Replace `::FLOAT` cast with `CAST(... AS FLOAT)`

**Option 3 — DB Browser for SQLite (visual interface):**
Download free from [sqlitebrowser.org](https://sqlitebrowser.org), open the .db file, and run queries in the Execute SQL tab.

---

## Key Results

After running the full ETL pipeline:

| Metric | Result |
|--------|--------|
| Clients migrated | 9 of 10 (1 excluded — invalid reference) |
| Projects migrated | 12 of 13 (1 excluded — orphaned) |
| Invoices migrated | 17 of 20 (2 excluded — orphaned/draft, 1 math error corrected) |
| Invoice math errors corrected | 2 |
| Status values standardized | 16 variant values → 3 standard codes |
| Date formats normalized | 3 formats → ISO standard (YYYY-MM-DD) |
| Post-migration financial variance | $0.00 (after corrections) |

---

## Skills & Tools

- **SQL** — DDL, DML, complex SELECT with JOINs, CASE expressions, aggregations, window functions
- **ETL Concepts** — Extract, Transform, Load; source-to-target mapping; data cleansing
- **Data Validation** — Pre- and post-migration reconciliation, record count and financial total verification
- **ERP Domain Knowledge** — Deltek Vision, Deltek Vantagepoint, billing types (T&M, Fixed Fee, Milestone, NTE), AR aging
- **Data Quality** — Issue classification, exception logging, remediation documentation
- **SSIS/SSRS** — Concepts applied here in SQL; hands-on experience from Colaberry SQL Server BI/EDW Developer certification

---

## About Me

I'm a data conversion and ERP migration specialist with 8+ years of experience executing ETL processes across enterprise financial systems including Deltek Vantagepoint, Deltek Vision, and Workday Financials. I'm currently completing a B.S. in Management Information Systems at George Mason University (December 2026) and recently earned a SQL Server BI/EDW Developer certification through Colaberry School of Data Science & Analytics.

📧 CarolWarner12@outlook.com  
🔗 [LinkedIn](https://linkedin.com/in/carolwarner)

---

*This project uses entirely fictional data. No real client information was used.*
