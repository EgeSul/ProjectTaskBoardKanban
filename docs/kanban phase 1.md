# Kanban Project Task Board Database

A realistic, industry-standard **MS SQL Server** database project designed around a Kanban task management workflow. Rather than building a static schema in a single pass, this project follows a phased **SDLC (Software Development Life Cycle)** approach—each phase is developed, documented, and pushed to GitHub incrementally with clear changelogs to reflect real-world software versioning.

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

## Business Rules

* **Board & Column Structure:** Each project is represented as a Board (`Panolar`), and its workflow stages are stored as ordered Columns (`Sutunlar`) (e.g., *To Do → In Progress → Testing → Done*).
* **WIP (Work In Progress) Limit Enforcement:** If a column has a defined `WipLimiti` (e.g., *In Progress* allows a maximum of 3 tasks), the database validates capacity whenever a new task is inserted or an existing card is moved into that column. If the limit is reached, the operation is rejected with a custom error (`THROW 50001`).
* **Atomic Card Movement & Reordering:** When a task is moved to a specific position (`SiraNo`) in another column, the gap in the source column is closed, space is shifted open in the target column, and the card is updated within a single transaction. If any step fails, a `ROLLBACK` is triggered so board ordering is never corrupted.
* **Automatic Counters & Audit Trail:** Application-level code never manually increments/decrements column task counts or writes audit logs. Both responsibilities are handled exclusively by **Triggers**, guaranteeing data consistency regardless of how records are modified.
* **Flexible Multi-Tagging:** A task can have multiple tags (e.g., *Bug*, *Urgent*, *Backend*), and a tag can be assigned to multiple tasks (`N:M`). Composite primary keys ensure the same tag cannot be assigned to the same task twice.
* **User Security & History Preservation:** Passwords are never stored in plain text (`VARBINARY(32)` compatible with `SHA2_256`). When a user leaves the system, they are not physically deleted; instead, `AktifMi = 0` is set (**Soft Delete**) so historical task ownership remains intact.

---

## Conceptual Data Model & Relationship Map

The schema is designed to strictly adhere to **3NF (Third Normal Form)** and intentionally configures foreign key delete rules to avoid MS SQL Server's **Error 1785 (Multiple Cascade Paths)**.

```text
[Kullanicilar] 1 ───< N [Panolar] 1 ───< N [Sutunlar] 1 ───< N [Gorevler]
       │                                                           │   │
       ├────────────── (OlusturanId / AtananId) ───────────────────┘   │
       │                                                               │
       │                                        [Etiketler] 1 ──< N [GorevEtiketleri] N >── 1 [Gorevler]
       │                                                               │
       └───────────────────────────────────────────────────────> [GorevLoglari] (GorevId: ON DELETE SET NULL)
```

### Table Schema Overview

* **`Kullanicilar` (Users):** `KullaniciId`, `AdSoyad`, `Eposta` (`UNIQUE`), `SifreHash`, `Rol`, `AktifMi`, `KayitTarihi`
* **`Panolar` (Boards):** `PanoId`, `PanoAdi`, `Aciklama`, `OlusturanId` (`FK -> Kullanicilar`), `OlusturmaTarihi`
* **`Sutunlar` (Columns):** `SutunId`, `PanoId` (`FK -> Panolar`), `SutunAdi`, `SiraNo`, `WipLimiti`, `GorevSayisi`
* **`Gorevler` (Tasks - Main Table):** `GorevId`, `SutunId` (`FK -> Sutunlar`), `OlusturanId` (`FK -> Kullanicilar`), `AtananId` (`FK -> Kullanicilar`, `NULL`), `Baslik`, `Aciklama`, `Oncelik` (`1: Low`, `2: Medium`, `3: High`), `SiraNo`, `SonTarih`, `OlusturmaTarihi`
* **`Etiketler` (Tags):** `EtiketId`, `EtiketAdi` (`UNIQUE`), `RenkKodu`
* **`GorevEtiketleri` (Task Tags - N:M Junction Table):** `GorevId` (`PK`, `FK`), `EtiketId` (`PK`, `FK`)
* **`GorevLoglari` (Task Audit Logs):** `LogId`, `GorevId` (`FK`, `NULL`), `IslemTipi`, `EskiSutunId`, `YeniSutunId`, `Aciklama`, `IslemTarihi`
