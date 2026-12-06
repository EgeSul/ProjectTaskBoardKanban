# Project Task Board (Kanban) — MS SQL Server Database

![SQL Server](https://img.shields.io/badge/SQL%20Server-LocalDB-red.svg)
![T-SQL](https://img.shields.io/badge/Language-T--SQL-blue.svg)
![Schema](https://img.shields.io/badge/Schema-3NF%20Normalized-brightgreen.svg)
![Architecture](https://img.shields.io/badge/Architecture-Stored%20Procedure%20Driven-orange.svg)
![Concurrency](https://img.shields.io/badge/Concurrency-UPDLOCK%20%7C%20Transactions-purple.svg)
![SDLC](https://img.shields.io/badge/Workflow-Phased%20SDLC-informational.svg)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

**Course:** BİL205 — Database Management Systems II  
**Author:** Ege Sül  
**Database Name:** `VTYS2`  
**Target Environment:** Microsoft SQL Server — `(localdb)\MSSQLLocalDB` (Windows Authentication)

A realistic, industry-standard **MS SQL Server** database architecture designed around a Kanban project task management workflow. Rather than building a static schema in a single pass, the project follows a phased **SDLC (Software Development Life Cycle)** approach—developed, documented, and versioned incrementally on GitHub.

The system enforces an encapsulated data access model where the application layer (e.g., Windows Forms) never writes directly to tables, interacting exclusively through uniformly named stored procedures (`usp_Gorev_*`).

---

## Key Architectural Highlights

* **WIP (Work In Progress) Limit Enforcement:** Attempting to insert a task into or move a card into a column at full capacity is rejected at the database engine level with `THROW 50001`.
* **Atomic Card Movement & Reordering:** Card movement and deletion procedures use `BEGIN TRAN`, `TRY...CATCH`, `SET XACT_ABORT ON`, and row-level locking (`UPDLOCK, HOLDLOCK`) to guarantee sequence (`SiraNo`) integrity and prevent race conditions.
* **Multi-Row Safe Triggers:** Column task counters and audit trails (`GorevLoglari`) are maintained set-based via `inserted`/`deleted` virtual tables, ensuring consistency even under bulk DML operations.
* **Flexible Multi-Tagging (`N:M`):** Composite primary keys on `GorevEtiketleri` allow multiple tags per task while preventing duplicate tag assignments at the schema level.
* **Security & History Preservation:** Passwords are stored as `SHA2_256` hashes (`VARBINARY(32)`), departing users are deactivated via **Soft Delete** (`AktifMi = 0`), and audit logs for deleted tasks are preserved via `ON DELETE SET NULL`.

---

## Project Roadmap

| Phase | Scope | Deliverable | Key Technical Highlights |
| :--- | :--- | :--- | :--- |
| **Phase 1** | Analysis, Business Rules & ER Architecture | `README.md` (Initial Draft) | 3NF normalization, 1:N & N:M relationships, SQL Server delete rules |
| **Phase 2** | Database & Table Schema (DDL) | `kurulum.sql` (Part 1) | Idempotent scripts (`DROP ... IF EXISTS`), `CHECK`, `UNIQUE`, `DEFAULT`, `VARBINARY` |
| **Phase 3** | UDF, View & Trigger Layer | `kurulum.sql` (Part 2) | Scalar UDFs, `INSERTED`/`DELETED` virtual tables, multi-row trigger safety |
| **Phase 4** | Stored Procedures & Transactions | `kurulum.sql` (Part 3) | 6 Stored Procedures, `SCOPE_IDENTITY()`, `OUTPUT`, dynamic `NULL` filtering, `BEGIN TRAN` + `TRY...CATCH` + `THROW` |
| **Phase 5 (Final)** | Seed Data, Testing & Defense Prep | `kurulum.sql`, `deneme.sql`, `README.md` | Realistic seed data, edge-case & error scenario testing, 10-minute technical walkthrough |

---

## Repository Structure

```text
EgeSul/
├── kurulum.sql
├── deneme.sql
├── README.md
└── docs/
    ├── Kanban phase 1.md
    ├── Kanban phase 2.md
    ├── Kanban phase 3.md
    ├── Kanban phase 4.md
    └── Deneme readme.md
```

| File | Scope |
| :--- | :--- |
| [`kurulum.sql`](kurulum.sql) | Idempotent database setup (`DROP ... IF EXISTS`), 7 tables, 2 UDFs, 1 View, 2 Triggers, 6 Stored Procedures, and seed data. |
| [`deneme.sql`](deneme.sql) | End-to-end verification script testing all SPs, UDFs, Views, Triggers, `THROW` error codes, and `ROLLBACK` scenarios. |
| [`docs/Kanban phase 1.md`](docs/Kanban%20phase%201.md) | Phase 1 — Requirements analysis, business rules, and conceptual ER architecture. |
| [`docs/Kanban phase 2.md`](docs/Kanban%20phase%202.md) | Phase 2 — DDL schema design, data types, constraints, and delete rules (SQL Server Error 1785 prevention). |
| [`docs/Kanban phase 3.md`](docs/Kanban%20phase%203.md) | Phase 3 — UDF, View, and multi-row safe Trigger layer design. |
| [`docs/Kanban phase 4.md`](docs/Kanban%20phase%204.md) | Phase 4 — 6 Stored Procedures architecture, `SCOPE_IDENTITY()`, `EXISTS` filtering, and standardized error codes. |
| [`docs/Deneme readme.md`](docs/Deneme%20readme.md) | Guide to the 11 test steps in `deneme.sql`, expected outputs, and error/rollback proofs. |

---

## Database Architecture & ER Diagram

The schema is normalized to **3NF** across **7 tables** (including 1 `N:M` junction table) and configures foreign key delete rules intentionally to avoid MS SQL Server's **Error 1785 (Multiple Cascade Paths)**.

```mermaid
erDiagram
    Kullanicilar ||--o{ Panolar : "creates (OlusturanId)"
    Kullanicilar ||--o{ Gorevler : "creates (OlusturanId)"
    Kullanicilar ||--o{ Gorevler : "assigned to (AtananId)"
    Panolar ||--o{ Sutunlar : "contains (PanoId)"
    Sutunlar ||--o{ Gorevler : "holds (SutunId)"
    Gorevler ||--o{ GorevEtiketleri : "has (GorevId)"
    Etiketler ||--o{ GorevEtiketleri : "tagged on (EtiketId)"
    Gorevler |o--o{ GorevLoglari : "logged in (GorevId)"

    Kullanicilar {
        int KullaniciId PK
        nvarchar AdSoyad
        nvarchar Eposta UK
        varbinary SifreHash
        nvarchar Rol
        bit AktifMi
        datetime2 KayitTarihi
    }

    Panolar {
        int PanoId PK
        nvarchar PanoAdi
        nvarchar Aciklama
        int OlusturanId FK
        datetime2 OlusturmaTarihi
    }

    Sutunlar {
        int SutunId PK
        int PanoId FK
        nvarchar SutunAdi
        int SiraNo
        int WipLimiti
        int GorevSayisi
    }

    Gorevler {
        int GorevId PK
        int SutunId FK
        int OlusturanId FK
        int AtananId FK
        nvarchar Baslik
        nvarchar Aciklama
        tinyint Oncelik
        int SiraNo
        date SonTarih
        datetime2 OlusturmaTarihi
    }

    Etiketler {
        int EtiketId PK
        nvarchar EtiketAdi UK
        char RenkKodu
    }

    GorevEtiketleri {
        int GorevId PK, FK
        int EtiketId PK, FK
    }

    GorevLoglari {
        int LogId PK
        int GorevId FK
        nvarchar IslemTipi
        int EskiSutunId
        int YeniSutunId
        nvarchar Aciklama
        datetime2 IslemTarihi
    }
```

---

## Stored Procedures

| Procedure Name | Parameters | Description |
| :--- | :--- | :--- |
| `dbo.usp_Gorev_Ekle` | `@SutunId INT`, `@OlusturanId INT`, `@Baslik NVARCHAR(150)`, `@Aciklama NVARCHAR(1000) = NULL`, `@Oncelik TINYINT = 2`, `@AtananId INT = NULL`, `@SonTarih DATE = NULL`, `@YeniGorevId INT OUTPUT` | Inserts a new task after validating input, active user status, and WIP limits; returns the new ID via `OUTPUT` using `SCOPE_IDENTITY()`. |
| `dbo.usp_Gorev_Guncelle` | `@GorevId INT`, `@Baslik NVARCHAR(150)`, `@Aciklama NVARCHAR(1000) = NULL`, `@Oncelik TINYINT = 2`, `@AtananId INT = NULL`, `@SonTarih DATE = NULL` | Validates task existence and business rules before updating task details; throws `50002` if the record is not found. |
| `dbo.usp_Gorev_Sil` | `@GorevId INT` | Deletes the task inside a transaction and shifts subsequent cards in the same column up by `1` (`SiraNo - 1`) to close ordering gaps. |
| `dbo.usp_Gorev_Listele` | `@PanoId INT = NULL` | Lists tasks with board, column, user names, concatenated tags (`STRING_AGG`), and both UDF outputs. Returns all boards when `@PanoId` is `NULL`. |
| `dbo.usp_Gorev_Ara` | `@PanoId INT = NULL`, `@SutunId INT = NULL`, `@AtananId INT = NULL`, `@Oncelik TINYINT = NULL`, `@EtiketId INT = NULL`, `@AramaMetni NVARCHAR(100) = NULL` | Optional-parameter search that ignores `NULL` filters and uses `EXISTS` for tag filtering to avoid row duplication. |
| `dbo.usp_Gorev_Tasi` | `@GorevId INT`, `@HedefSutunId INT`, `@HedefSiraNo INT = 1` | Atomically moves or reorders a task using `BEGIN TRAN`, `TRY...CATCH`, and `UPDLOCK, HOLDLOCK`; rolls back on WIP limit breach or any error. |

*Standardized `THROW` Error Codes:* `50001` (WIP limit full) · `50002` (Task not found) · `50003` (Column not found) · `50004` (Empty title) · `50005` (User not found or inactive) · `50006` (Invalid priority).

---

## User-Defined Functions (UDFs), Views & Triggers

| Object Name | Type | Parameters / Event | Description |
| :--- | :--- | :--- | :--- |
| `dbo.ufn_GorevGecikmeDurumu` | Scalar UDF | `@SonTarih DATE` → `NVARCHAR(20)` | Compares the due date against the system date and returns `Tarihsiz`, `Gecikmiş`, `Bugün Son`, or `Zamanında` (used in `vw_PanoOzeti`, `usp_Gorev_Listele`, and `usp_Gorev_Ara`). |
| `dbo.ufn_SutunDolulukOrani` | Scalar UDF | `@SutunId INT` → `DECIMAL(5,2)` | Calculates the column's fill percentage relative to `WipLimiti`; returns `NULL` for unlimited columns (used in `vw_PanoOzeti` and `usp_Gorev_Listele`). |
| `dbo.vw_PanoOzeti` | View | — | Uses both UDFs to summarize every board's column WIP limits, active task counts, fill percentages, and overdue task counts. |
| `dbo.trg_Gorev_SutunSayacGuncelle` | Trigger | `Gorevler` (`AFTER INSERT, UPDATE, DELETE`) | Automatically synchronizes `Sutunlar.GorevSayisi` for all affected columns using set-based logic. |
| `dbo.trg_Gorev_Logla` | Trigger | `Gorevler` (`AFTER INSERT, UPDATE, DELETE`) | Logs `EKLEME`, `SILME`, `TASIMA`, `ATAMA`, and `GUNCELLEME` events into `GorevLoglari`; ignores pure `SiraNo` shifts to prevent log spam. |

---

## Setup & Execution

Windows Forms / ADO.NET compatible connection string:
```text
Server=(localdb)\MSSQLLocalDB;Database=VTYS2_253750008;Integrated Security=True;
```

1. Connect to `(localdb)\MSSQLLocalDB` in SSMS using **Windows Authentication**.
2. Execute [`kurulum.sql`](kurulum.sql) (fully idempotent and safe to re-run on both fresh and existing LocalDB instances).
3. Execute [`deneme.sql`](deneme.sql) to verify all stored procedures, functions, triggers, and `TRY...CATCH` error/rollback scenarios.