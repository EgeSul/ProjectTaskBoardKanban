# Phase 4: Stored Procedures & Transactions — `VTYS2`

## Project Roadmap

| Phase                 | Scope                                      | Deliverable                              | Key Technical Highlights                                                                                            |
| :-------------------- | :----------------------------------------- | :--------------------------------------- | :------------------------------------------------------------------------------------------------------------------ |
| **Phase 1**           | Analysis, Business Rules & ER Architecture | `README.md` (Initial Draft)              | 3NF normalization, 1:N & N:M relationships, SQL Server delete rules                                                 |
| **Phase 2**           | Database & Table Schema (DDL)              | `kurulum.sql` (Part 1)                   | Idempotent scripts (`DROP ... IF EXISTS`), `CHECK`, `UNIQUE`, `DEFAULT`, `VARBINARY`                                |
| **Phase 3**           | UDF, View & Trigger Layer                  | `kurulum.sql` (Part 2)                   | Scalar UDFs, `INSERTED`/`DELETED` virtual tables, multi-row trigger safety                                          |
| **Phase 4 (Current)** | Stored Procedures & Transactions           | `kurulum.sql` (Part 3)                   | 6 Stored Procedures, `SCOPE_IDENTITY()`, `OUTPUT`, dynamic `NULL` filtering, `BEGIN TRAN` + `TRY...CATCH` + `THROW` |
| **Phase 5 (Final)**   | Seed Data, Testing & Defense Prep          | `kurulum.sql`, `deneme.sql`, `README.md` | Realistic seed data, edge-case & error scenario testing, 10-minute technical walkthrough                            |

---

## 1. Stored Procedures & Business Rules

Instead of sending raw `INSERT`, `UPDATE`, or `DELETE` statements directly to the tables, the application layer performs all data access through uniformly named stored procedures (`usp_Gorev_*`). This architecture centralizes business rules, preserves data consistency, and exposes a clean, encapsulated data access layer ready for any desktop or web client (e.g., Windows Forms).

---

## 2. Stored Procedure Catalog

| Procedure Name | Parameters | Return / Output | Description |
| :--- | :--- | :--- | :--- |
| `dbo.usp_Gorev_Ekle` | `@SutunId INT`, `@OlusturanId INT`, `@Baslik NVARCHAR(150)`, `@Aciklama NVARCHAR(1000) = NULL`, `@Oncelik TINYINT = 2`, `@AtananId INT = NULL`, `@SonTarih DATE = NULL`, `@YeniGorevId INT OUTPUT` | `@YeniGorevId` (`SCOPE_IDENTITY()`) | Validates input, active user status, and column WIP limits; inserts the task at the end of the column and returns the new ID via an `OUTPUT` parameter. |
| `dbo.usp_Gorev_Guncelle` | `@GorevId INT`, `@Baslik NVARCHAR(150)`, `@Aciklama NVARCHAR(1000) = NULL`, `@Oncelik TINYINT = 2`, `@AtananId INT = NULL`, `@SonTarih DATE = NULL` | None (Errors via `THROW`) | Verifies task existence, title/priority validity, and assignee active status before updating task details. |
| `dbo.usp_Gorev_Sil` | `@GorevId INT` | None (Transaction-protected) | Deletes the task inside a `BEGIN TRAN` + `TRY...CATCH` block and shifts subsequent cards in the same column up by `1` (`SiraNo - 1`) to eliminate ordering gaps. |
| `dbo.usp_Gorev_Listele` | `@PanoId INT = NULL` | Result Set (`SELECT`) | Lists tasks with board, column, creator/assignee names, concatenated tags (`STRING_AGG`), and both UDFs (`ufn_GorevGecikmeDurumu`, `ufn_SutunDolulukOrani`). Returns all boards when `@PanoId` is `NULL`. |
| `dbo.usp_Gorev_Ara` | `@PanoId INT = NULL`, `@SutunId INT = NULL`, `@AtananId INT = NULL`, `@Oncelik TINYINT = NULL`, `@EtiketId INT = NULL`, `@AramaMetni NVARCHAR(100) = NULL` | Result Set (`SELECT`) | Performs dynamic multi-criteria search; disables filters passed as `NULL`, uses `EXISTS` for tag filtering to prevent row duplication, and includes `ufn_GorevGecikmeDurumu`. |
| `dbo.usp_Gorev_Tasi` | `@GorevId INT`, `@HedefSutunId INT`, `@HedefSiraNo INT = 1` | None (Atomic Business SP) | Atomically reorders a card within the same column or moves it to another column using `BEGIN TRAN` + `TRY...CATCH` and row-level locking (`UPDLOCK`, `HOLDLOCK`). Rolls back all changes if the target WIP limit is full or any error occurs. |

---

## 3. Standardized Business Rule Error Codes (`THROW`)

| Error Code | Error Message / Cause | Thrown By |
| :--- | :--- | :--- |
| **`50001`** | Target column's WIP (Work In Progress) limit is full. | `usp_Gorev_Ekle`, `usp_Gorev_Tasi` |
| **`50002`** | Requested task record was not found. | `usp_Gorev_Guncelle`, `usp_Gorev_Sil`, `usp_Gorev_Tasi` |
| **`50003`** | Target column record was not found. | `usp_Gorev_Ekle`, `usp_Gorev_Tasi` |
| **`50004`** | Task title cannot be empty or whitespace only. | `usp_Gorev_Ekle`, `usp_Gorev_Guncelle` |
| **`50005`** | Creator or assignee user was not found or is inactive (`AktifMi = 0`). | `usp_Gorev_Ekle`, `usp_Gorev_Guncelle` |
| **`50006`** | Priority value is outside the allowed range (`1: Low`, `2: Medium`, `3: High`). | `usp_Gorev_Ekle`, `usp_Gorev_Guncelle` |

---

## 4. Phase 4 Technical Design Decisions

* **`SCOPE_IDENTITY()` over `@@IDENTITY`:** When `usp_Gorev_Ekle` inserts a task, `trg_Gorev_Logla` fires and generates a separate `IDENTITY` (`LogId`) in `GorevLoglari`. Using `SCOPE_IDENTITY()` guarantees that only the true `GorevId` from `Gorevler` is returned.
* **Concurrency & WIP Protection (`UPDLOCK`, `HOLDLOCK`):** Inside `usp_Gorev_Tasi`, both the moving task and the target column row are locked until the transaction completes, preventing race conditions where two simultaneous requests could exceed a column's WIP limit.
* **Same-Column vs. Cross-Column Move Logic:** Reordering a card within the same column does not change the column's total task count; therefore, WIP limit enforcement is applied only during cross-column transfers.
* **Preventing Row Duplication in Multi-Tag Search (`EXISTS`):** In `usp_Gorev_Ara`, the `@EtiketId` filter is implemented using an `EXISTS` subquery rather than a direct `JOIN`, ensuring tasks with multiple tags are never duplicated in the result set.
* **Guaranteed Rollback (`SET XACT_ABORT ON`):** Transactional procedures (`usp_Gorev_Sil`, `usp_Gorev_Tasi`) combine `SET XACT_ABORT ON` with `IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;` so no orphaned open transactions remain even after unexpected runtime errors.

---

## 5. Atomic Card Movement Flow (`usp_Gorev_Tasi`)

```mermaid
flowchart TD
    A[Start usp_Gorev_Tasi] --> B[BEGIN TRAN + Lock Task & Target Column]
    B --> C{Task & Target Column Exist?}
    C -- No --> E1[THROW 50002 / 50003]
    C -- Yes --> D{Moving to Different Column?}
    D -- Yes --> F{Target WIP Limit Full?}
    F -- Yes --> E2[THROW 50001]
    F -- No --> G[Close Gap in Source Column & Open Slot in Target]
    D -- No --> H[Reorder Cards Within Same Column]
    G --> I[Update Task SutunId & SiraNo]
    H --> I
    I --> J[Triggers Sync Counters & Write Audit Log]
    J --> K[COMMIT TRANSACTION]
    E1 --> R[CATCH: ROLLBACK TRANSACTION]
    E2 --> R
```