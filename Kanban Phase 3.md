# Phase 3: User-Defined Functions (UDF), Views & Trigger Layer — `VTYS2`

## Project Roadmap

| Phase                 | Scope                                      | Deliverable                              | Key Technical Highlights                                                                                            |
| :-------------------- | :----------------------------------------- | :--------------------------------------- | :------------------------------------------------------------------------------------------------------------------ |
| **Phase 1**           | Analysis, Business Rules & ER Architecture | `README.md` (Initial Draft)              | 3NF normalization, 1:N & N:M relationships, SQL Server delete rules                                                 |
| **Phase 2**           | Database & Table Schema (DDL)              | `kurulum.sql` (Part 1)                   | Idempotent scripts (`DROP ... IF EXISTS`), `CHECK`, `UNIQUE`, `DEFAULT`, `VARBINARY`                                |
| **Phase 3 (Current)** | UDF, View & Trigger Layer                  | `kurulum.sql` (Part 2)                   | Scalar UDFs, `INSERTED`/`DELETED` virtual tables, multi-row trigger safety                                          |
| **Phase 4**           | Stored Procedures & Transactions           | `kurulum.sql` (Part 3)                   | 6 Stored Procedures, `SCOPE_IDENTITY()`, `OUTPUT`, dynamic `NULL` filtering, `BEGIN TRAN` + `TRY...CATCH` + `THROW` |
| **Phase 5 (Final)**   | Seed Data, Testing & Defense Prep          | `kurulum.sql`, `deneme.sql`, `README.md` | Realistic seed data, edge-case & error scenario testing, 10-minute technical walkthrough                            |

---

## 1. Layer Purpose & Idempotency

This layer centralizes recurring business calculations, provides live board reporting, and enforces automatic counter synchronization and audit logging directly at the database engine level—ensuring data consistency regardless of which client or query modifies the tables.

* **Dependent-to-Independent Cleanup:** To keep `kurulum.sql` idempotent, all Phase 3 objects are dropped in reverse dependency order (`DROP TRIGGER IF EXISTS`, `DROP VIEW IF EXISTS`, then `DROP FUNCTION IF EXISTS`) before being recreated.

---

## 2. User-Defined Functions (UDFs)

| Function Name | Parameters | Return Type | Used In | Description |
| :--- | :--- | :--- | :--- | :--- |
| `dbo.ufn_GorevGecikmeDurumu` | `@SonTarih DATE` | `NVARCHAR(20)` | `vw_PanoOzeti`, `usp_Gorev_Listele`, `usp_Gorev_Ara` | Evaluates a task's due date against the current system date and returns its schedule status. |
| `dbo.ufn_SutunDolulukOrani` | `@SutunId INT` | `DECIMAL(5,2)` | `vw_PanoOzeti`, `usp_Gorev_Listele` | Computes a column's fill percentage relative to its `WipLimiti`. |

### 1. `dbo.ufn_GorevGecikmeDurumu`
Standardizes deadline status evaluation across views and stored procedures.
* **Return States:**
  * `Tarihsiz` (*No Date*) — when `@SonTarih IS NULL`.
  * `Gecikmiş` (*Overdue*) — when `@SonTarih` is earlier than the current date.
  * `Bugün Son` (*Due Today*) — when `@SonTarih` equals the current date.
  * `Zamanında` (*On Time*) — when `@SonTarih` is in the future.
* **Design Note:** Centralizing this logic in a scalar UDF prevents duplicated `CASE` expressions across reporting views and search procedures.

### 2. `dbo.ufn_SutunDolulukOrani`
Calculates how full a Kanban column is relative to its Work-In-Progress limit.
* **Business Rules:** If `WipLimiti IS NULL` (an unlimited column such as *To Do* or *Done*), the function intentionally returns `NULL` rather than `0` or throwing a divide-by-zero error.
* **Design Note (Integer Division Protection):** Multiplies the task count by the decimal literal `100.0` before dividing by `WipLimiti`, preventing T-SQL's integer division truncation trap.

---

## 3. Views

| View Name | Referenced Objects | Description |
| :--- | :--- | :--- |
| `dbo.vw_PanoOzeti` | `Panolar`, `Sutunlar`, `Gorevler`, `ufn_SutunDolulukOrani`, `ufn_GorevGecikmeDurumu` | Provides a live, column-level summary of every board in a single query. |

### `dbo.vw_PanoOzeti`
Delivers a real-time dashboard snapshot of all Kanban boards without requiring complex client-side joins.
* **Exposed Metrics:** Board and column identifiers, `WipLimiti`, active `GorevSayisi`, live fill percentage (`ufn_SutunDolulukOrani`), and overdue task count (via `ufn_GorevGecikmeDurumu`).
* **Design Note:** Uses `LEFT JOIN` from `Sutunlar` to `Gorevler` so empty columns still appear in the summary with `0` tasks rather than being filtered out.

---

## 4. Triggers

| Trigger Name | Table | Event | Description |
| :--- | :--- | :--- | :--- |
| `dbo.trg_Gorev_SutunSayacGuncelle` | `dbo.Gorevler` | `AFTER INSERT, UPDATE, DELETE` | Automatically synchronizes `Sutunlar.GorevSayisi` for all affected columns. |
| `dbo.trg_Gorev_Logla` | `dbo.Gorevler` | `AFTER INSERT, UPDATE, DELETE` | Automatically records task lifecycle events into `GorevLoglari`. |

### 1. `dbo.trg_Gorev_SutunSayacGuncelle`
Maintains accurate, real-time task counts on every column without relying on application code.
* **Execution Flow:** Collects all distinct `SutunId` values from both `inserted` and `deleted` virtual tables and recalculates their `GorevSayisi` in a single set-based `UPDATE`.
* **Performance Guard:** Exits immediately if `@@ROWCOUNT = 0`, or if the operation is an `UPDATE` where `SutunId` was not modified (e.g., editing a task's title or description).

### 2. `dbo.trg_Gorev_Logla`
Builds an immutable audit trail of all meaningful task changes in `GorevLoglari`.
* **Tracked Event Types:**
  * `EKLEME` (*Insert*) — New task created.
  * `SILME` (*Delete*) — Task permanently removed.
  * `TASIMA` (*Move*) — Task transferred to a different column (`EskiSutunId` -> `YeniSutunId`).
  * `ATAMA` (*Assign*) — Task assignee (`AtananId`) changed.
  * `GUNCELLEME` (*Update*) — Meaningful task fields modified.
* **FK-Safe Deletion Logging:** Because a deleted row no longer exists in `Gorevler` during `AFTER DELETE`, `GorevLoglari.GorevId` is written as `NULL` to avoid foreign key violations, while the deleted task's original ID and title are preserved in `Aciklama`.
* **Log Spam Prevention:** Pure `SiraNo` shifts (caused when neighboring cards are reordered during a drag-and-drop move) are intentionally ignored so the audit table is never flooded with noise.

---

## 5. Phase 3 Technical Design Decisions

* **Multi-Row Safety (Set-Based Triggers):** Both triggers process the `inserted` and `deleted` virtual tables in a set-based manner rather than assigning single scalar variables (`SELECT @Id = GorevId FROM inserted`). This guarantees zero data loss during bulk `INSERT`, `UPDATE`, or `DELETE` statements.
* **`SET NOCOUNT ON` Enforcement:** Included at the top of both triggers to suppress extra *"N row(s) affected"* messages from internal DML statements, preventing unexpected behavior in client drivers (e.g., WinForms / ADO.NET).
* **Zero Application-Layer Trust:** Neither column counters nor audit logs can be bypassed by direct SQL scripts or buggy application code—integrity is enforced strictly inside the database engine.

---

## 6. Programmable Layer Architecture

```mermaid
flowchart LR
    subgraph Tables ["Core Tables"]
        P[Panolar]
        S[Sutunlar]
        G[Gorevler]
        L[GorevLoglari]
    end

    subgraph Triggers ["Trigger Layer (AFTER INSERT / UPDATE / DELETE)"]
        T1[trg_Gorev_SutunSayacGuncelle]
        T2[trg_Gorev_Logla]
    end

    subgraph Reporting ["UDF & View Layer"]
        F1[ufn_GorevGecikmeDurumu]
        F2[ufn_SutunDolulukOrani]
        V1[vw_PanoOzeti]
    end

    G -->|DML Event| T1
    G -->|DML Event| T2
    T1 -->|Sync GorevSayisi| S
    T2 -->|Write Audit Trail| L

    P --> V1
    S --> V1
    G --> V1
    F1 --> V1
    F2 --> V1
```