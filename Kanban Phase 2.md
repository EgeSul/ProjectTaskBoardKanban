# Phase 2: Database & Table Schema (DDL) — `VTYS2`

## Project Roadmap

| Phase                 | Scope                                      | Deliverable                              | Key Technical Highlights                                                                                            |
| :-------------------- | :----------------------------------------- | :--------------------------------------- | :------------------------------------------------------------------------------------------------------------------ |
| **Phase 1**           | Analysis, Business Rules & ER Architecture | `README.md` (Initial Draft)              | 3NF normalization, 1:N & N:M relationships, SQL Server delete rules                                                 |
| **Phase 2 (Current)** | Database & Table Schema (DDL)              | `kurulum.sql` (Part 1)                   | Idempotent scripts (`DROP ... IF EXISTS`), `CHECK`, `UNIQUE`, `DEFAULT`, `VARBINARY`                                |
| **Phase 3**           | UDF, View & Trigger Layer                  | `kurulum.sql` (Part 2)                   | Scalar UDFs, `INSERTED`/`DELETED` virtual tables, multi-row trigger safety                                          |
| **Phase 4**           | Stored Procedures & Transactions           | `kurulum.sql` (Part 3)                   | 6 Stored Procedures, `SCOPE_IDENTITY()`, `OUTPUT`, dynamic `NULL` filtering, `BEGIN TRAN` + `TRY...CATCH` + `THROW` |
| **Phase 5 (Final)**   | Seed Data, Testing & Defense Prep          | `kurulum.sql`, `deneme.sql`, `README.md` | Realistic seed data, edge-case & error scenario testing, 10-minute technical walkthrough                            |

---

## 1. Database Lifecycle & Idempotency

To guarantee that the script runs cleanly and repeatedly on a fresh LocalDB instance without errors, a two-layered cleanup mechanism is implemented:

* **Safely Closing Active Connections (`SINGLE_USER`):** If `kurulum.sql` is re-executed while SSMS or another client holds an open connection to `VTYS2`, SQL Server normally throws a *"Cannot drop database because it is currently in use"* error. The script switches to `USE master;`, runs `ALTER DATABASE ... SET SINGLE_USER WITH ROLLBACK IMMEDIATE;` to terminate active sessions and roll back open transactions, and then executes `DROP DATABASE IF EXISTS` for a clean rebuild.
* **Reverse Foreign Key Drop Order:** To support re-running only the table creation block without dropping the entire database, `DROP TABLE IF EXISTS` statements are ordered **child-to-parent** (`GorevLoglari` and `GorevEtiketleri` first, `Kullanicilar` last). This prevents foreign key reference errors during teardown.
* **Environment Independence:** Physical `.mdf`/`.ldf` file paths are intentionally omitted from `CREATE DATABASE`. The script automatically uses the default data directory of `(localdb)\MSSQLLocalDB` on any machine.

---

## 2. Data Type & Constraint Design Decisions

Data types and constraints were chosen deliberately for storage efficiency, character safety, and data integrity:

* **`NVARCHAR` over `VARCHAR`:** Default LocalDB installations use an English collation, which can corrupt Turkish characters (`ş, ğ, ı, İ, ö, ü`) in `VARCHAR` columns. `NVARCHAR` provides full Unicode support across all environments.
* **`DATETIME2(0)` over `DATETIME`:** Legacy `DATETIME` consumes 8 bytes and does not support dates prior to 1753. `DATETIME2(0)` provides second-level precision in just 6 bytes and follows modern SQL Server standards.
* **`VARBINARY(32)` for `SifreHash`:** Passwords are never stored in plain text. Because SQL Server's `HASHBYTES('SHA2_256', ...)` outputs exactly 32 bytes (256 bits) of binary data, `VARBINARY(32)` matches the hash output size precisely.
* **Standardized Constraint Naming:** Every constraint uses an explicit naming convention (`PK_` Primary Key, `FK_` Foreign Key, `UQ_` Unique, `CK_` Check, `DF_` Default). When a violation occurs, the exact broken rule is immediately identifiable from the error message.

---

## 3. Table-by-Table Architectural Details (7 Tables)

### 1. `Kullanicilar` (Users)
Stores all system actors and their authorization roles.
* **Key Columns:** `KullaniciId` (`PK`), `AdSoyad`, `Eposta` (`UQ`), `SifreHash` (`VARBINARY(32)`), `Rol`, `AktifMi` (`BIT`), `KayitTarihi`.
* **Business Rules:** `UQ_Kullanicilar_Eposta` prevents duplicate email registrations. `CK_Kullanicilar_Rol` restricts roles strictly to `'Admin'`, `'ProjeYoneticisi'`, and `'Uye'`.
* **Design Note:** `AktifMi` implements **Soft Delete**. Rather than physically deleting departing users, they are deactivated so historical boards and tasks never lose their creator reference.

### 2. `Panolar` (Boards)
Defines individual Kanban boards for projects or team workflows (`1:N` with `Kullanicilar`).
* **Key Columns:** `PanoId` (`PK`), `PanoAdi`, `Aciklama`, `OlusturanId` (`FK -> Kullanicilar`), `OlusturmaTarihi`.
* **Delete Rule:** `ON DELETE NO ACTION`. Prevents accidental physical deletion of a user who owns active boards.

### 3. `Sutunlar` (Columns)
Stores the ordered workflow stages of a board (e.g., *To Do, In Progress, Testing, Done*) (`1:N` with `Panolar`).
* **Key Columns:** `SutunId` (`PK`), `PanoId` (`FK -> Panolar`), `SutunAdi`, `SiraNo`, `WipLimiti` (nullable), `GorevSayisi`.
* **Business Rules:**
  * `UQ_Sutunlar_PanoSira (PanoId, SiraNo)`: Prevents two columns on the same board from sharing the same position index.
  * `CK_Sutunlar_WipLimiti`: Allows `NULL` (unlimited) or a minimum value of `1`. Zero or negative limits are rejected.
  * `CK_Sutunlar_GorevSayisi`: Guarantees the trigger-managed task counter can never drop below `0`.
* **Delete Rule:** `ON DELETE CASCADE`. Deleting a board automatically cleans up its columns.

### 4. `Gorevler` (Tasks — Main Table)
Holds all Kanban cards (`1:N` with `Sutunlar` and `Kullanicilar`).
* **Key Columns:** `GorevId` (`PK`), `SutunId` (`FK`), `OlusturanId` (`FK`), `AtananId` (`FK`, nullable), `Baslik`, `Aciklama`, `Oncelik` (`TINYINT`), `SiraNo`, `SonTarih` (`DATE`), `OlusturmaTarihi`.
* **Business Rules:** `Oncelik` uses `TINYINT` (1 byte) constrained by `CHECK (Oncelik IN (1, 2, 3))` (`1: Low`, `2: Medium`, `3: High`). `AtananId` is nullable to allow newly created tasks to sit unassigned in the backlog.
* **Critical Delete Rule (Preventing SQL Server Error 1785):** `Gorevler` has two direct foreign keys to `Kullanicilar` (`OlusturanId`, `AtananId`) plus an indirect path via `Panolar -> Sutunlar -> Gorevler`. SQL Server prohibits multiple cascade paths to the same parent table (**Error 1785**). Setting all three FKs on `Gorevler` to `ON DELETE NO ACTION` both prevents this schema error and protects non-empty columns from accidental deletion.

### 5. `Etiketler` (Tags)
A lookup table used to categorize tasks (e.g., *Bug, Backend, Urgent*).
* **Key Columns:** `EtiketId` (`PK`), `EtiketAdi` (`UQ`), `RenkKodu` (`CHAR(7)`).
* **Business Rules:** `CK_Etiketler_RenkKodu` enforces valid 6-digit Hex color codes (e.g., `#3B82F6`) using a `LIKE '#[0-9A-Fa-f]...'` pattern.

### 6. `GorevEtiketleri` (Task Tags — N:M Junction Table)
Enables many-to-many tagging between tasks and tags.
* **Key Columns:** `GorevId` (`PK, FK -> Gorevler`), `EtiketId` (`PK, FK -> Etiketler`).
* **Design Note:** Uses a **Composite Primary Key** instead of a surrogate `IDENTITY` column. This uniquely identifies each mapping and prevents assigning the same tag to the same task twice at the database level.
* **Delete Rule:** Both FKs use `ON DELETE CASCADE`; if a task or tag is deleted, the corresponding junction row is automatically removed.

### 7. `GorevLoglari` (Task Audit Trail)
Records critical task lifecycle events via triggers.
* **Key Columns:** `LogId` (`PK`), `GorevId` (`FK -> Gorevler`, nullable), `IslemTipi`, `EskiSutunId`, `YeniSutunId`, `Aciklama`, `IslemTarihi`.
* **Delete Rule:** `GorevId` uses `ON DELETE SET NULL`. If a task is deleted, its audit history is preserved with `GorevId` set to `NULL`.
* **Design Note:** `EskiSutunId` and `YeniSutunId` intentionally have no foreign key constraints—an audit log captures a point-in-time historical snapshot and must remain intact even if a column is later removed.

---

## 4. Database Architecture & ER Diagram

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