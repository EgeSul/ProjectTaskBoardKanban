/* ============================================================================
   PROJECT  : Kanban Project Task Board (DBMS II)
   DATABASE : VTYS2_253750008
   FILE     : deneme.sql
   PURPOSE  : Step-by-step testing and verification of all SP, UDF, View,
              Trigger, THROW, and ROLLBACK scenarios.
   ============================================================================ */

USE VTYS2;
GO

SET NOCOUNT ON;

PRINT N'=== 1. BAŞLANGIÇ DURUMU: TABLO SATIR SAYILARI VE VIEW ÖZETİ ===';
SELECT 'Kullanicilar'    AS TabloAdi, COUNT(*) AS SatirSayisi FROM dbo.Kullanicilar
UNION ALL SELECT 'Panolar',           COUNT(*) FROM dbo.Panolar
UNION ALL SELECT 'Sutunlar',          COUNT(*) FROM dbo.Sutunlar
UNION ALL SELECT 'Gorevler',          COUNT(*) FROM dbo.Gorevler
UNION ALL SELECT 'Etiketler',         COUNT(*) FROM dbo.Etiketler
UNION ALL SELECT 'GorevEtiketleri',   COUNT(*) FROM dbo.GorevEtiketleri
UNION ALL SELECT 'GorevLoglari',      COUNT(*) FROM dbo.GorevLoglari;

-- Verifies that triggers accurately maintain GorevSayisi with seed data and both UDFs execute properly
SELECT * FROM dbo.vw_PanoOzeti ORDER BY PanoId, SiraNo;
GO

PRINT N'=== 2. UDF DOĞRUDAN TESTLERİ ===';
DECLARE @Bugun DATE = CAST(SYSDATETIME() AS DATE);
SELECT
    dbo.ufn_GorevGecikmeDurumu(DATEADD(DAY, -3, @Bugun)) AS GecmisTest,
    dbo.ufn_GorevGecikmeDurumu(@Bugun)                   AS BugunTest,
    dbo.ufn_GorevGecikmeDurumu(DATEADD(DAY, 5, @Bugun))  AS GelecekTest,
    dbo.ufn_GorevGecikmeDurumu(NULL)                     AS TarihsizTest,
    dbo.ufn_SutunDolulukOrani(1)                         AS LimitsizSutun_NULL,
    dbo.ufn_SutunDolulukOrani(2)                         AS TamDoluSutun_Yuzde100,
    dbo.ufn_SutunDolulukOrani(3)                         AS YariDoluSutun_Yuzde50;
GO

PRINT N'=== 3. SP #1: usp_Gorev_Ekle (OUTPUT + SCOPE_IDENTITY() + TRIGGER) ===';
DECLARE @EklenenGorevId INT;
DECLARE @Haftaya DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));

EXEC dbo.usp_Gorev_Ekle
    @SutunId     = 1,
    @OlusturanId = 1,
    @Baslik      = N'LocalDB kurulum doğrulama testi',
    @Aciklama    = N'deneme.sql üzerinden eklenen örnek görev.',
    @Oncelik     = 3,
    @AtananId    = 4,
    @SonTarih    = @Haftaya,
    @YeniGorevId = @EklenenGorevId OUTPUT;

PRINT CONCAT(N'Başarıyla eklendi! SCOPE_IDENTITY() ile dönen YeniGorevId = ', @EklenenGorevId);

-- Trigger proof: SutunId = 1 counter incremented 3 -> 4 and an EKLEME (INSERT) log was recorded in GorevLoglari
SELECT SutunId, SutunAdi, GorevSayisi FROM dbo.Sutunlar WHERE SutunId = 1;
SELECT TOP 1 * FROM dbo.GorevLoglari WHERE GorevId = @EklenenGorevId ORDER BY LogId DESC;

PRINT N'=== 4. HATA TESTİ #1: WIP LİMİTİ DOLU SÜTUNA EKLEME (THROW 50001) ===';
BEGIN TRY
    DECLARE @BosaId INT;
    -- Should throw 50001 because SutunId = 2 (In Progress) is at 3/3 WIP capacity
    EXEC dbo.usp_Gorev_Ekle
        @SutunId     = 2,
        @OlusturanId = 1,
        @Baslik      = N'WIP limitini aşan görev',
        @YeniGorevId = @BosaId OUTPUT;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[BEKLENEN HATA YAKALANDI] Kod: ', ERROR_NUMBER(), N' | Mesaj: ', ERROR_MESSAGE());
END CATCH;

PRINT N'=== 5. HATA TESTİ #2: PASİF KULLANICIYA ATAMA (THROW 50005) ===';
BEGIN TRY
    DECLARE @PasifTestId INT;
    -- Should throw 50005 because KullaniciId = 10 (Kaan Yıldız) has AktifMi = 0
    EXEC dbo.usp_Gorev_Ekle
        @SutunId     = 1,
        @OlusturanId = 1,
        @AtananId    = 10,
        @Baslik      = N'Pasif kullanıcı testi',
        @YeniGorevId = @PasifTestId OUTPUT;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[BEKLENEN HATA YAKALANDI] Kod: ', ERROR_NUMBER(), N' | Mesaj: ', ERROR_MESSAGE());
END CATCH;

PRINT N'=== 6. SP #2: usp_Gorev_Guncelle (ATAMA LOGU + HATA 50002) ===';
EXEC dbo.usp_Gorev_Guncelle
    @GorevId  = @EklenenGorevId,
    @Baslik   = N'LocalDB kurulum doğrulama testi (Güncellendi)',
    @Aciklama = N'Atanan kişi 4 -> 5 olarak değiştirildi.',
    @Oncelik  = 2,
    @AtananId = 5,
    @SonTarih = @Haftaya;

SELECT TOP 2 * FROM dbo.GorevLoglari WHERE GorevId = @EklenenGorevId ORDER BY LogId DESC;

BEGIN TRY
    EXEC dbo.usp_Gorev_Guncelle
        @GorevId = 9999,
        @Baslik  = N'Olmayan görev';
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[BEKLENEN HATA YAKALANDI] Kod: ', ERROR_NUMBER(), N' | Mesaj: ', ERROR_MESSAGE());
END CATCH;

PRINT N'=== 7. SP #4: usp_Gorev_Listele (Pano 1 — Etiketler ve 2 UDF ile) ===';
EXEC dbo.usp_Gorev_Listele @PanoId = 1;

PRINT N'=== 8. SP #5: usp_Gorev_Ara (İsteğe Bağlı NULL Parametreli Arama) ===';
-- 8A: All filters NULL -> returns all tasks
EXEC dbo.usp_Gorev_Ara;
-- -- 8B: Only High-priority tasks containing 'SQL'
EXEC dbo.usp_Gorev_Ara @Oncelik = 3, @AramaMetni = N'SQL';
-- 8C: Only tasks tagged with 'Bug' (EtiketId = 1) (without row duplication)
EXEC dbo.usp_Gorev_Ara @EtiketId = 1;

PRINT N'=== 9. SP #6 (İŞ SP): usp_Gorev_Tasi — ROLLBACK VE BAŞARILI TAŞIMA ===';
-- 9A: ERROR & ROLLBACK PROOF (Attempting to move a task from SutunId 1 into full 3/3 SutunId 2)
PRINT N'--- 9A: Dolu sütuna taşıma öncesi görev durumu ---';
SELECT GorevId, SutunId, SiraNo, Baslik FROM dbo.Gorevler WHERE GorevId = 1;

BEGIN TRY
    EXEC dbo.usp_Gorev_Tasi @GorevId = 1, @HedefSutunId = 2, @HedefSiraNo = 1;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[ROLLBACK KANITI - HATA YAKALANDI] Kod: ', ERROR_NUMBER(), N' | Mesaj: ', ERROR_MESSAGE());
END CATCH;

PRINT N'--- 9A: Hata sonrası görev durumu (SutunId=1 ve SiraNo=1 bozulmamış olmalı) ---';
SELECT GorevId, SutunId, SiraNo, Baslik FROM dbo.Gorevler WHERE GorevId = 1;

-- 9B: SUCCESSFUL CROSS-COLUMN MOVE (GorevId = 4: SutunId 2 -> SutunId 3, position 1)
EXEC dbo.usp_Gorev_Tasi @GorevId = 4, @HedefSutunId = 3, @HedefSiraNo = 1;

-- Counters should reflect Sutun 2 (3 -> 2), Sutun 3 (1 -> 2), with a TASIMA (MOVE) log recorded
SELECT SutunId, SutunAdi, WipLimiti, GorevSayisi, dbo.ufn_SutunDolulukOrani(SutunId) AS DolulukYuzde
FROM dbo.Sutunlar
WHERE SutunId IN (2, 3);

SELECT GorevId, SutunId, SiraNo, Baslik FROM dbo.Gorevler WHERE SutunId IN (2, 3) ORDER BY SutunId, SiraNo;
SELECT TOP 1 * FROM dbo.GorevLoglari WHERE GorevId = 4 ORDER BY LogId DESC;

-- 9C: REORDERING WITHIN THE SAME COLUMN (Move the 3rd card in SutunId 1 to position 1)
EXEC dbo.usp_Gorev_Tasi @GorevId = 3, @HedefSutunId = 1, @HedefSiraNo = 1;
SELECT GorevId, SutunId, SiraNo, Baslik FROM dbo.Gorevler WHERE SutunId = 1 ORDER BY SiraNo;

PRINT N'=== 10. SP #3: usp_Gorev_Sil (ON DELETE SET NULL + SILME LOGU + HATA 50002) ===';
EXEC dbo.usp_Gorev_Sil @GorevId = @EklenenGorevId;

-- Previous audit logs of the deleted task are preserved (GorevId set to NULL) and a SILME (DELETE) log was added
SELECT TOP 5 * FROM dbo.GorevLoglari ORDER BY LogId DESC;

BEGIN TRY
    EXEC dbo.usp_Gorev_Sil @GorevId = 9999;
END TRY
BEGIN CATCH
    PRINT CONCAT(N'[BEKLENEN HATA YAKALANDI] Kod: ', ERROR_NUMBER(), N' | Mesaj: ', ERROR_MESSAGE());
END CATCH;

PRINT N'=== 11. FİNAL ÖZET: CANLI PANO DURUMU ===';
SELECT * FROM dbo.vw_PanoOzeti ORDER BY PanoId, SiraNo;
GO