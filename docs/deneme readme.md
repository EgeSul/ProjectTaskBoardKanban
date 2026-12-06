# `deneme.sql` — Test Scenarios & Verification Guide

[← Back to Main README](../README.md)

This document summarizes the **11 verification steps** executed by [`deneme.sql`](../deneme.sql) on the `VTYS2` database, along with the expected results to observe at each stage.

> **Note:** All negative test cases in the script (`THROW 50001`, `50002`, `50005`, and `ROLLBACK`) are caught inside controlled `BEGIN TRY ... BEGIN CATCH` blocks. As a result, the script runs to completion **without red errors**; caught business-rule violations are reported in the SSMS **Messages** tab with the `[BEKLENEN HATA YAKALANDI]` (*Expected Error Caught*) label.

## Test Steps Summary

| Step | Tested Object / Rule | Action Performed | Expected Result / Proof |
| :---: | :--- | :--- | :--- |
| **1** | Initial State & `vw_PanoOzeti` | Queries row counts for all 7 tables and `vw_PanoOzeti`. | Each main table contains ≥10 rows; `Sutunlar.GorevSayisi` is automatically populated by triggers. |
| **2** | `ufn_GorevGecikmeDurumu`, `ufn_SutunDolulukOrani` | Calls both UDFs directly across all edge cases. | Returns `Gecikmiş`, `Bugün Son`, `Zamanında`, `Tarihsiz`, and fill rates `NULL`, `100.00`, `50.00`. |
| **3** | `usp_Gorev_Ekle` + 2 Triggers | Inserts a new task into Board 1 / `Yapılacak` (*To Do*). | Returns `@YeniGorevId` via `SCOPE_IDENTITY()`; `SutunId=1` counter increments `3 -> 4`; an `EKLEME` log is recorded. |
| **4** | Business Rule Error (`THROW 50001`) | Attempts to insert a task into full 3/3 `SutunId=2` (*In Progress*). | Error `50001` is caught; no row is inserted. |
| **5** | Business Rule Error (`THROW 50005`) | Attempts to assign a task to inactive user `KullaniciId=10` (`AktifMi=0`). | Error `50005` is caught; assignment to an inactive user is rejected. |
| **6** | `usp_Gorev_Guncelle` + `THROW 50002` | Updates the assignee of the Step 3 task from `4 -> 5`; then tests non-existent ID `9999`. | Valid update generates an `ATAMA` log; ID `9999` triggers error `50002`. |
| **7** | `usp_Gorev_Listele` | Lists tasks with `@PanoId = 1`. | Tags are concatenated in a single cell via `STRING_AGG`, and both UDF outputs appear as columns. |
| **8** | `usp_Gorev_Ara` | 3 calls: all `NULL`, `@Oncelik=3 + @AramaMetni='SQL'`, and `@EtiketId=1`. | `NULL` filters are ignored; tag search returns distinct tasks without row duplication. |
| **9** | `usp_Gorev_Tasi` (`ROLLBACK` & Success) | **9A:** Move into full `SutunId=2` (`50001` + `ROLLBACK`). **9B:** Move `SutunId 2 -> 3`. **9C:** Reorder within the same column. | **9A:** `GorevId=1` remains unchanged. **9B:** Counters update `3->2` and `1->2`, and a `TASIMA` log is recorded. **9C:** Order updates without triggering WIP enforcement. |
| **10** | `usp_Gorev_Sil` + `ON DELETE SET NULL` | Deletes the Step 3 task; then tests non-existent ID `9999`. | Existing logs have `GorevId` set to `NULL` (history preserved) and a `SILME` log is added; ID `9999` triggers `50002`. |
| **11** | Final Summary (`vw_PanoOzeti`) | Queries the live board state after all tests complete. | Column counters, fill percentages, and overdue task counts match the final state exactly. |

## Execution Order

1. First, execute [`kurulum.sql`](../kurulum.sql) to build `VTYS2` from scratch.
2. Next, execute [`deneme.sql`](../deneme.sql) in a single run and inspect both the **Results** and **Messages** tabs together.