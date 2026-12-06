/* ============================================================================
   PROJECT  : Kanban Project Task Board (DBMS II)
   DATABASE : VTYS2
   PART 1   : Database Creation and Table Schemas (DDL)
   ============================================================================ */

USE master;
GO

-- Terminates active connections and drops the database if the script is re-executedIF DB_ID(N'VTYS2') IS NOT NULL
BEGIN
    ALTER DATABASE VTYS2 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE IF EXISTS VTYS2;
END
GO

CREATE DATABASE VTYS2;
GO

USE VTYS2;
GO

-- Drops tables in reverse FK order to support partial script re-executionDROP TABLE IF EXISTS GorevLoglari;
DROP TABLE IF EXISTS GorevEtiketleri;
DROP TABLE IF EXISTS Etiketler;
DROP TABLE IF EXISTS Gorevler;
DROP TABLE IF EXISTS Sutunlar;
DROP TABLE IF EXISTS Panolar;
DROP TABLE IF EXISTS Kullanicilar;
GO

/* ----------------------------------------------------------------------------
   1. KULLANICILAR (Users)
   SifreHash is stored as VARBINARY(32) to support potential WinForms login in the spring semester.
   ---------------------------------------------------------------------------- */
CREATE TABLE Kullanicilar (
    KullaniciId  INT IDENTITY(1,1) NOT NULL,
    AdSoyad      NVARCHAR(100)     NOT NULL,
    Eposta       NVARCHAR(150)     NOT NULL,
    SifreHash    VARBINARY(32)     NOT NULL,
    Rol          NVARCHAR(20)      NOT NULL CONSTRAINT DF_Kullanicilar_Rol DEFAULT (N'Uye'),
    AktifMi      BIT               NOT NULL CONSTRAINT DF_Kullanicilar_AktifMi DEFAULT (1),
    KayitTarihi  DATETIME2(0)      NOT NULL CONSTRAINT DF_Kullanicilar_KayitTarihi DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Kullanicilar PRIMARY KEY (KullaniciId),
    CONSTRAINT UQ_Kullanicilar_Eposta UNIQUE (Eposta),
    CONSTRAINT CK_Kullanicilar_Rol CHECK (Rol IN (N'Admin', N'ProjeYoneticisi', N'Uye'))
);
GO

/* ----------------------------------------------------------------------------
   2. PANOLAR (Boards)
   ---------------------------------------------------------------------------- */
CREATE TABLE Panolar (
    PanoId           INT IDENTITY(1,1) NOT NULL,
    PanoAdi          NVARCHAR(100)     NOT NULL,
    Aciklama         NVARCHAR(500)     NULL,
    OlusturanId      INT               NOT NULL,
    OlusturmaTarihi  DATETIME2(0)      NOT NULL CONSTRAINT DF_Panolar_OlusturmaTarihi DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Panolar PRIMARY KEY (PanoId),
    CONSTRAINT FK_Panolar_Olusturan FOREIGN KEY (OlusturanId)
        REFERENCES Kullanicilar(KullaniciId) ON DELETE NO ACTION
);
GO

/* ----------------------------------------------------------------------------
   3. SUTUNLAR (Columns)
   If WipLimiti is NULL, the column has no WIP limit (e.g., To Do or Done).
   GorevSayisi is automatically maintained by a Trigger.
   ---------------------------------------------------------------------------- */
CREATE TABLE Sutunlar (
    SutunId      INT IDENTITY(1,1) NOT NULL,
    PanoId       INT               NOT NULL,
    SutunAdi     NVARCHAR(50)      NOT NULL,
    SiraNo       INT               NOT NULL,
    WipLimiti    INT               NULL,
    GorevSayisi  INT               NOT NULL CONSTRAINT DF_Sutunlar_GorevSayisi DEFAULT (0),

    CONSTRAINT PK_Sutunlar PRIMARY KEY (SutunId),
    CONSTRAINT FK_Sutunlar_Panolar FOREIGN KEY (PanoId)
        REFERENCES Panolar(PanoId) ON DELETE CASCADE,
    CONSTRAINT UQ_Sutunlar_PanoSira UNIQUE (PanoId, SiraNo),
    CONSTRAINT CK_Sutunlar_SiraNo CHECK (SiraNo >= 1),
    CONSTRAINT CK_Sutunlar_WipLimiti CHECK (WipLimiti IS NULL OR WipLimiti >= 1),
    CONSTRAINT CK_Sutunlar_GorevSayisi CHECK (GorevSayisi >= 0)
);
GO

/* ----------------------------------------------------------------------------
   4. GOREVLER (Tasks - Main Table)
   Oncelik (Priority): 1 = Low, 2 = Medium, 3 = High
   ---------------------------------------------------------------------------- */
CREATE TABLE Gorevler (
    GorevId          INT IDENTITY(1,1) NOT NULL,
    SutunId          INT               NOT NULL,
    OlusturanId      INT               NOT NULL,
    AtananId         INT               NULL,
    Baslik           NVARCHAR(150)     NOT NULL,
    Aciklama         NVARCHAR(1000)    NULL,
    Oncelik          TINYINT           NOT NULL CONSTRAINT DF_Gorevler_Oncelik DEFAULT (2),
    SiraNo           INT               NOT NULL CONSTRAINT DF_Gorevler_SiraNo DEFAULT (1),
    SonTarih         DATE              NULL,
    OlusturmaTarihi  DATETIME2(0)      NOT NULL CONSTRAINT DF_Gorevler_OlusturmaTarihi DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_Gorevler PRIMARY KEY (GorevId),
    CONSTRAINT FK_Gorevler_Sutunlar FOREIGN KEY (SutunId)
        REFERENCES Sutunlar(SutunId) ON DELETE NO ACTION,
    CONSTRAINT FK_Gorevler_Olusturan FOREIGN KEY (OlusturanId)
        REFERENCES Kullanicilar(KullaniciId) ON DELETE NO ACTION,
    CONSTRAINT FK_Gorevler_Atanan FOREIGN KEY (AtananId)
        REFERENCES Kullanicilar(KullaniciId) ON DELETE NO ACTION,
    CONSTRAINT CK_Gorevler_Oncelik CHECK (Oncelik IN (1, 2, 3)),
    CONSTRAINT CK_Gorevler_SiraNo CHECK (SiraNo >= 1)
);
GO

/* ----------------------------------------------------------------------------
   5. ETIKETLER (Tags)
   ---------------------------------------------------------------------------- */
CREATE TABLE Etiketler (
    EtiketId   INT IDENTITY(1,1) NOT NULL,
    EtiketAdi  NVARCHAR(40)      NOT NULL,
    RenkKodu   CHAR(7)           NOT NULL CONSTRAINT DF_Etiketler_RenkKodu DEFAULT ('#3B82F6'),

    CONSTRAINT PK_Etiketler PRIMARY KEY (EtiketId),
    CONSTRAINT UQ_Etiketler_EtiketAdi UNIQUE (EtiketAdi),
    CONSTRAINT CK_Etiketler_RenkKodu CHECK (
        RenkKodu LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'
    )
);
GO

/* ----------------------------------------------------------------------------
   6. GOREVETIKETLERI (Task Tags - Many-to-Many / N:M Junction Table)
   ---------------------------------------------------------------------------- */
CREATE TABLE GorevEtiketleri (
    GorevId   INT NOT NULL,
    EtiketId  INT NOT NULL,

    CONSTRAINT PK_GorevEtiketleri PRIMARY KEY (GorevId, EtiketId),
    CONSTRAINT FK_GorevEtiketleri_Gorevler FOREIGN KEY (GorevId)
        REFERENCES Gorevler(GorevId) ON DELETE CASCADE,
    CONSTRAINT FK_GorevEtiketleri_Etiketler FOREIGN KEY (EtiketId)
        REFERENCES Etiketler(EtiketId) ON DELETE CASCADE
);
GO

/* ----------------------------------------------------------------------------
   7. GOREVLOGLARI (Task Logs - Audit Trail Table Populated by Triggers)
   ---------------------------------------------------------------------------- */
CREATE TABLE GorevLoglari (
    LogId        INT IDENTITY(1,1) NOT NULL,
    GorevId      INT               NULL,
    IslemTipi    NVARCHAR(20)      NOT NULL,
    EskiSutunId  INT               NULL,
    YeniSutunId  INT               NULL,
    Aciklama     NVARCHAR(300)     NOT NULL,
    IslemTarihi  DATETIME2(0)      NOT NULL CONSTRAINT DF_GorevLoglari_IslemTarihi DEFAULT (SYSDATETIME()),

    CONSTRAINT PK_GorevLoglari PRIMARY KEY (LogId),
    CONSTRAINT FK_GorevLoglari_Gorevler FOREIGN KEY (GorevId)
        REFERENCES Gorevler(GorevId) ON DELETE SET NULL,
    CONSTRAINT CK_GorevLoglari_IslemTipi CHECK (
        IslemTipi IN (N'EKLEME', N'TASIMA', N'ATAMA', N'GUNCELLEME', N'SILME')
    )
);
GO

/* ============================================================================
   PROJECT  : Kanban Project Task Board (DBMS II)
   DATABASE : VTYS2
   PART 2   : User-Defined Functions (UDF), Views, and Trigger Layer
   ============================================================================ */

-- Drops objects from dependent to independent for idempotency
DROP TRIGGER  IF EXISTS dbo.trg_Gorev_Logla;
DROP TRIGGER  IF EXISTS dbo.trg_Gorev_SutunSayacGuncelle;
DROP VIEW     IF EXISTS dbo.vw_PanoOzeti;
DROP FUNCTION IF EXISTS dbo.ufn_SutunDolulukOrani;
DROP FUNCTION IF EXISTS dbo.ufn_GorevGecikmeDurumu;
GO

/* ----------------------------------------------------------------------------
   1. UDF: dbo.ufn_GorevGecikmeDurumu
   Returns the schedule/delay status of a task as text based on its due date.
   ---------------------------------------------------------------------------- */
CREATE FUNCTION dbo.ufn_GorevGecikmeDurumu (
    @SonTarih DATE
)
RETURNS NVARCHAR(20)
AS
BEGIN
    DECLARE @Bugun DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @Durum NVARCHAR(20);

    IF @SonTarih IS NULL
        SET @Durum = N'Tarihsiz';
    ELSE IF @SonTarih < @Bugun
        SET @Durum = N'Gecikmiş';
    ELSE IF @SonTarih = @Bugun
        SET @Durum = N'Bugün Son';
    ELSE
        SET @Durum = N'Zamanında';

    RETURN @Durum;
END;
GO

/* ----------------------------------------------------------------------------
   2. UDF: dbo.ufn_SutunDolulukOrani
   Returns the column's fill percentage relative to its WIP limit.
   Returns NULL intentionally if WipLimiti is NULL (unlimited column).
   ---------------------------------------------------------------------------- */
CREATE FUNCTION dbo.ufn_SutunDolulukOrani (
    @SutunId INT
)
RETURNS DECIMAL(5, 2)
AS
BEGIN
    DECLARE @GorevSayisi INT;
    DECLARE @WipLimiti   INT;
    DECLARE @Oran        DECIMAL(5, 2);

    SELECT
        @GorevSayisi = GorevSayisi,
        @WipLimiti   = WipLimiti
    FROM dbo.Sutunlar
    WHERE SutunId = @SutunId;

    IF @WipLimiti IS NULL OR @WipLimiti <= 0
        SET @Oran = NULL;
    ELSE
        -- Multiplying by 100.0 avoids the integer division trap in T-SQL
        SET @Oran = CAST((@GorevSayisi * 100.0) / @WipLimiti AS DECIMAL(5, 2));

    RETURN @Oran;
END;
GO

/* ----------------------------------------------------------------------------
   3. VIEW: dbo.vw_PanoOzeti
   Provides a live, column-level summary of boards utilizing both UDFs.
   ---------------------------------------------------------------------------- */
CREATE VIEW dbo.vw_PanoOzeti
AS
SELECT
    p.PanoId,
    p.PanoAdi,
    s.SutunId,
    s.SutunAdi,
    s.SiraNo,
    s.WipLimiti,
    s.GorevSayisi,
    dbo.ufn_SutunDolulukOrani(s.SutunId) AS DolulukOraniYuzde,
    SUM(
        CASE
            WHEN dbo.ufn_GorevGecikmeDurumu(g.SonTarih) = N'Gecikmiş' THEN 1
            ELSE 0
        END
    ) AS GecikmisGorevSayisi
FROM dbo.Panolar p
INNER JOIN dbo.Sutunlar s
    ON s.PanoId = p.PanoId
LEFT JOIN dbo.Gorevler g
    ON g.SutunId = s.SutunId
GROUP BY
    p.PanoId,
    p.PanoAdi,
    s.SutunId,
    s.SutunAdi,
    s.SiraNo,
    s.WipLimiti,
    s.GorevSayisi;
GO

/* ----------------------------------------------------------------------------
   4. TRIGGER: dbo.trg_Gorev_SutunSayacGuncelle
   Recalculates the GorevSayisi counter for all affected columns in a multi-row
   safe manner whenever tasks are inserted, deleted, or moved between columns.
   ---------------------------------------------------------------------------- */
CREATE TRIGGER dbo.trg_Gorev_SutunSayacGuncelle
ON dbo.Gorevler
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Exit early if no rows were affected
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    -- Skip counter update on UPDATE if SutunId did not change (e.g., title edit)
    IF EXISTS (SELECT 1 FROM inserted)
       AND EXISTS (SELECT 1 FROM deleted)
       AND NOT UPDATE(SutunId)
        RETURN;

    -- Synchronize task counts for all affected source and target columns in a single query
    UPDATE s
    SET s.GorevSayisi = (
        SELECT COUNT(*)
        FROM dbo.Gorevler g
        WHERE g.SutunId = s.SutunId
    )
    FROM dbo.Sutunlar s
    WHERE s.SutunId IN (
        SELECT SutunId FROM inserted
        UNION
        SELECT SutunId FROM deleted
    );
END;
GO

/* ----------------------------------------------------------------------------
   5. TRIGGER: dbo.trg_Gorev_Logla
   Automatically logs task insertions, deletions, column moves, assignments,
   and field updates into GorevLoglari. Multi-row safe.
   ---------------------------------------------------------------------------- */
CREATE TRIGGER dbo.trg_Gorev_Logla
ON dbo.Gorevler
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- 1) INSERT
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.GorevLoglari (GorevId, IslemTipi, EskiSutunId, YeniSutunId, Aciklama)
        SELECT
            i.GorevId,
            N'EKLEME',
            NULL,
            i.SutunId,
            CONCAT(N'Yeni görev eklendi: ', i.Baslik)
        FROM inserted i;
        RETURN;
    END

    -- 2) DELETE
    -- GorevId is set to NULL to avoid FK violations since the task is deleted;
    -- the deleted task's ID and title are preserved in the Aciklama column.
    IF EXISTS (SELECT 1 FROM deleted) AND NOT EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO dbo.GorevLoglari (GorevId, IslemTipi, EskiSutunId, YeniSutunId, Aciklama)
        SELECT
            NULL,
            N'SILME',
            d.SutunId,
            NULL,
            CONCAT(N'Görev silindi (Eski ID: ', d.GorevId, N'): ', d.Baslik)
        FROM deleted d;
        RETURN;
    END

    -- 3) UPDATE
    -- Logs only meaningful field changes to prevent spam logs caused by
    -- SiraNo shifts (when neighboring cards are reordered).
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO dbo.GorevLoglari (GorevId, IslemTipi, EskiSutunId, YeniSutunId, Aciklama)
        SELECT
            i.GorevId,
            CASE
                WHEN i.SutunId <> d.SutunId THEN N'TASIMA'
                WHEN ISNULL(i.AtananId, -1) <> ISNULL(d.AtananId, -1) THEN N'ATAMA'
                ELSE N'GUNCELLEME'
            END,
            d.SutunId,
            i.SutunId,
            CASE
                WHEN i.SutunId <> d.SutunId
                    THEN CONCAT(N'Görev sütun değiştirdi: ', i.Baslik)
                WHEN ISNULL(i.AtananId, -1) <> ISNULL(d.AtananId, -1)
                    THEN CONCAT(
                        N'Atanan kişi değişti (Yeni Atanan ID: ',
                        ISNULL(CAST(i.AtananId AS NVARCHAR(20)), N'Atanmamış'),
                        N'): ',
                        i.Baslik
                    )
                ELSE CONCAT(N'Görev bilgileri güncellendi: ', i.Baslik)
            END
        FROM inserted i
        INNER JOIN deleted d
            ON i.GorevId = d.GorevId
        WHERE i.SutunId <> d.SutunId
           OR ISNULL(i.AtananId, -1) <> ISNULL(d.AtananId, -1)
           OR i.Baslik <> d.Baslik
           OR ISNULL(i.Aciklama, N'') <> ISNULL(d.Aciklama, N'')
           OR i.Oncelik <> d.Oncelik
           OR ISNULL(i.SonTarih, '1900-01-01') <> ISNULL(d.SonTarih, '1900-01-01');
    END
END;
GO


/* ============================================================================
   PROJECT  : Kanban Project Task Board (DBMS II)
   DATABASE : VTYS2_253750008
   PART 3   : Stored Procedure Layer (CRUD, Dynamic Search, and Business SP)
   ============================================================================ */

-- Drops existing procedures for idempotency
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Tasi;
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Ara;
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Listele;
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Sil;
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Guncelle;
DROP PROCEDURE IF EXISTS dbo.usp_Gorev_Ekle;
GO

/* ----------------------------------------------------------------------------
   1. SP: dbo.usp_Gorev_Ekle
   Inserts a new task and returns the new ID via OUTPUT using SCOPE_IDENTITY().
   Business Rule: Throws error 50001 if the column's WIP limit is full.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Ekle
    @SutunId      INT,
    @OlusturanId  INT,
    @Baslik       NVARCHAR(150),
    @Aciklama     NVARCHAR(1000) = NULL,
    @Oncelik      TINYINT        = 2,
    @AtananId     INT            = NULL,
    @SonTarih     DATE           = NULL,
    @YeniGorevId  INT            OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    -- 1) Input and entity validations
    IF NULLIF(LTRIM(RTRIM(@Baslik)), N'') IS NULL
        THROW 50004, N'Görev başlığı boş bırakılamaz.', 1;

    IF @Oncelik NOT IN (1, 2, 3)
        THROW 50006, N'Öncelik değeri 1 (Düşük), 2 (Orta) veya 3 (Yüksek) olmalıdır.', 1;

    IF NOT EXISTS (SELECT 1 FROM dbo.Kullanicilar WHERE KullaniciId = @OlusturanId AND AktifMi = 1)
        THROW 50005, N'Oluşturan kullanıcı bulunamadı veya pasif durumda.', 1;

    IF @AtananId IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.Kullanicilar WHERE KullaniciId = @AtananId AND AktifMi = 1)
        THROW 50005, N'Atanan kullanıcı bulunamadı veya pasif durumda.', 1;

    -- 2) Column existence and WIP limit check
    DECLARE @WipLimiti   INT;
    DECLARE @GorevSayisi INT;

    SELECT
        @WipLimiti   = WipLimiti,
        @GorevSayisi = GorevSayisi
    FROM dbo.Sutunlar
    WHERE SutunId = @SutunId;

    IF @@ROWCOUNT = 0
        THROW 50003, N'Hedef sütun bulunamadı.', 1;

    IF @WipLimiti IS NOT NULL AND @GorevSayisi >= @WipLimiti
        THROW 50001, N'Hedef sütunun WIP (iş) limiti dolu! Yeni görev eklenemez.', 1;

    -- 3) Calculate the next sequence number in the column and insert
    DECLARE @YeniSiraNo INT;
    SELECT @YeniSiraNo = ISNULL(MAX(SiraNo), 0) + 1
    FROM dbo.Gorevler
    WHERE SutunId = @SutunId;

    INSERT INTO dbo.Gorevler (
        SutunId, OlusturanId, AtananId, Baslik, Aciklama, Oncelik, SiraNo, SonTarih
    )
    VALUES (
        @SutunId, @OlusturanId, @AtananId, LTRIM(RTRIM(@Baslik)), @Aciklama, @Oncelik, @YeniSiraNo, @SonTarih
    );

-- Even though the trigger (GorevLoglari) generates its own IDENTITY, SCOPE_IDENTITY() returns only GorevId
SET @YeniGorevId = CAST(SCOPE_IDENTITY() AS INT);
END;
GO

/* ----------------------------------------------------------------------------
   2. SP: dbo.usp_Gorev_Guncelle
   Updates an existing task's title, description, priority, assignee, and due date.
   Business Rule: Throws error 50002 if the task is not found.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Guncelle
    @GorevId   INT,
    @Baslik    NVARCHAR(150),
    @Aciklama  NVARCHAR(1000) = NULL,
    @Oncelik   TINYINT        = 2,
    @AtananId  INT            = NULL,
    @SonTarih  DATE           = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Gorevler WHERE GorevId = @GorevId)
        THROW 50002, N'Güncellenecek görev bulunamadı.', 1;

    IF NULLIF(LTRIM(RTRIM(@Baslik)), N'') IS NULL
        THROW 50004, N'Görev başlığı boş bırakılamaz.', 1;

    IF @Oncelik NOT IN (1, 2, 3)
        THROW 50006, N'Öncelik değeri 1 (Düşük), 2 (Orta) veya 3 (Yüksek) olmalıdır.', 1;

    IF @AtananId IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.Kullanicilar WHERE KullaniciId = @AtananId AND AktifMi = 1)
        THROW 50005, N'Atanan kullanıcı bulunamadı veya pasif durumda.', 1;

    UPDATE dbo.Gorevler
    SET
        Baslik   = LTRIM(RTRIM(@Baslik)),
        Aciklama = @Aciklama,
        Oncelik  = @Oncelik,
        AtananId = @AtananId,
        SonTarih = @SonTarih
    WHERE GorevId = @GorevId;
END;
GO

/* ----------------------------------------------------------------------------
   3. SP: dbo.usp_Gorev_Sil
   Deletes a task and closes the SiraNo gap for subsequent cards in the same column.
   Business Rule: Throws error 50002 if the task is not found.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Sil
    @GorevId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @SutunId INT;
    DECLARE @SiraNo  INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT
            @SutunId = SutunId,
            @SiraNo  = SiraNo
        FROM dbo.Gorevler
        WHERE GorevId = @GorevId;

        IF @@ROWCOUNT = 0
            THROW 50002, N'Silinecek görev bulunamadı.', 1;

        DELETE FROM dbo.Gorevler
        WHERE GorevId = @GorevId;

        -- Shift subsequent cards up by 1 to prevent ordering gaps in the column
        UPDATE dbo.Gorevler
        SET SiraNo = SiraNo - 1
        WHERE SutunId = @SutunId
          AND SiraNo > @SiraNo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* ----------------------------------------------------------------------------
   4. SP: dbo.usp_Gorev_Listele
   Lists tasks with board, column, user, tag, and both UDF results.
   Lists all boards if @PanoId is passed as NULL.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Listele
    @PanoId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        g.GorevId,
        p.PanoId,
        p.PanoAdi,
        s.SutunId,
        s.SutunAdi,
        g.SiraNo,
        g.Baslik,
        g.Oncelik,
        CASE g.Oncelik
            WHEN 1 THEN N'Düşük'
            WHEN 2 THEN N'Orta'
            WHEN 3 THEN N'Yüksek'
        END AS OncelikMetni,
        kOlusturan.AdSoyad AS OlusturanAdSoyad,
        ISNULL(kAtanan.AdSoyad, N'Atanmamış') AS AtananAdSoyad,
        g.SonTarih,
        dbo.ufn_GorevGecikmeDurumu(g.SonTarih) AS GecikmeDurumu,
        dbo.ufn_SutunDolulukOrani(s.SutunId)  AS SutunDolulukYuzde,
        (
            SELECT STRING_AGG(e.EtiketAdi, N', ') WITHIN GROUP (ORDER BY e.EtiketAdi)
            FROM dbo.GorevEtiketleri ge
            INNER JOIN dbo.Etiketler e ON e.EtiketId = ge.EtiketId
            WHERE ge.GorevId = g.GorevId
        ) AS Etiketler,
        g.OlusturmaTarihi
    FROM dbo.Gorevler g
    INNER JOIN dbo.Sutunlar s
        ON s.SutunId = g.SutunId
    INNER JOIN dbo.Panolar p
        ON p.PanoId = s.PanoId
    INNER JOIN dbo.Kullanicilar kOlusturan
        ON kOlusturan.KullaniciId = g.OlusturanId
    LEFT JOIN dbo.Kullanicilar kAtanan
        ON kAtanan.KullaniciId = g.AtananId
    WHERE (@PanoId IS NULL OR p.PanoId = @PanoId)
    ORDER BY
        p.PanoId,
        s.SiraNo,
        g.SiraNo;
END;
GO

/* ----------------------------------------------------------------------------
   5. SP: dbo.usp_Gorev_Ara
   Optional-parameter search: any filter passed as NULL is ignored.
   Tag filtering uses EXISTS to prevent row duplication on multi-tagged tasks.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Ara
    @PanoId      INT           = NULL,
    @SutunId     INT           = NULL,
    @AtananId    INT           = NULL,
    @Oncelik     TINYINT       = NULL,
    @EtiketId    INT           = NULL,
    @AramaMetni  NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @AramaMetni = NULLIF(LTRIM(RTRIM(@AramaMetni)), N'');

    SELECT
        g.GorevId,
        p.PanoAdi,
        s.SutunAdi,
        g.SiraNo,
        g.Baslik,
        g.Aciklama,
        g.Oncelik,
        ISNULL(kAtanan.AdSoyad, N'Atanmamış') AS AtananAdSoyad,
        g.SonTarih,
        dbo.ufn_GorevGecikmeDurumu(g.SonTarih) AS GecikmeDurumu
    FROM dbo.Gorevler g
    INNER JOIN dbo.Sutunlar s
        ON s.SutunId = g.SutunId
    INNER JOIN dbo.Panolar p
        ON p.PanoId = s.PanoId
    LEFT JOIN dbo.Kullanicilar kAtanan
        ON kAtanan.KullaniciId = g.AtananId
    WHERE (@PanoId IS NULL OR p.PanoId = @PanoId)
      AND (@SutunId IS NULL OR g.SutunId = @SutunId)
      AND (@AtananId IS NULL OR g.AtananId = @AtananId)
      AND (@Oncelik IS NULL OR g.Oncelik = @Oncelik)
      AND (
            @AramaMetni IS NULL
            OR g.Baslik LIKE N'%' + @AramaMetni + N'%'
            OR g.Aciklama LIKE N'%' + @AramaMetni + N'%'
          )
      AND (
            @EtiketId IS NULL
            OR EXISTS (
                SELECT 1
                FROM dbo.GorevEtiketleri ge
                WHERE ge.GorevId = g.GorevId
                  AND ge.EtiketId = @EtiketId
            )
          )
    ORDER BY
        g.Oncelik DESC,
        ISNULL(g.SonTarih, '9999-12-31') ASC,
        g.GorevId ASC;
END;
GO

/* ----------------------------------------------------------------------------
   6. SP (BUSINESS SP): dbo.usp_Gorev_Tasi
   Atomically moves a task to another column or new position using BEGIN TRAN + TRY...CATCH.
   Rolls back all changes if the WIP limit is exceeded or an error occurs.
   ---------------------------------------------------------------------------- */
CREATE PROCEDURE dbo.usp_Gorev_Tasi
    @GorevId      INT,
    @HedefSutunId INT,
    @HedefSiraNo  INT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @HedefSiraNo IS NULL OR @HedefSiraNo < 1
        SET @HedefSiraNo = 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @EskiSutunId INT;
        DECLARE @EskiSiraNo  INT;

        -- 1) Read and lock the task being moved
        SELECT
            @EskiSutunId = SutunId,
            @EskiSiraNo  = SiraNo
        FROM dbo.Gorevler WITH (UPDLOCK, HOLDLOCK)
        WHERE GorevId = @GorevId;

        IF @@ROWCOUNT = 0
            THROW 50002, N'Taşınacak görev bulunamadı.', 1;

        -- 2) Validate and lock the target column (prevents concurrent WIP limit breaches)
        DECLARE @HedefWipLimiti   INT;
        DECLARE @HedefGorevSayisi INT;

        SELECT
            @HedefWipLimiti   = WipLimiti,
            @HedefGorevSayisi = GorevSayisi
        FROM dbo.Sutunlar WITH (UPDLOCK, HOLDLOCK)
        WHERE SutunId = @HedefSutunId;

        IF @@ROWCOUNT = 0
            THROW 50003, N'Hedef sütun bulunamadı.', 1;

        -- 3A) REORDERING WITHIN THE SAME COLUMN
        IF @EskiSutunId = @HedefSutunId
        BEGIN
            DECLARE @MevcutMaxSira INT;
            SELECT @MevcutMaxSira = COUNT(*)
            FROM dbo.Gorevler
            WHERE SutunId = @EskiSutunId;

            IF @HedefSiraNo > @MevcutMaxSira
                SET @HedefSiraNo = @MevcutMaxSira;

            IF @HedefSiraNo < @EskiSiraNo
            BEGIN
                -- Moving up: shift intermediate cards down by 1
                UPDATE dbo.Gorevler
                SET SiraNo = SiraNo + 1
                WHERE SutunId = @EskiSutunId
                  AND SiraNo >= @HedefSiraNo
                  AND SiraNo < @EskiSiraNo;
            END
            ELSE IF @HedefSiraNo > @EskiSiraNo
            BEGIN
                -- Moving down: shift intermediate cards up by 1
                UPDATE dbo.Gorevler
                SET SiraNo = SiraNo - 1
                WHERE SutunId = @EskiSutunId
                  AND SiraNo > @EskiSiraNo
                  AND SiraNo <= @HedefSiraNo;
            END

            UPDATE dbo.Gorevler
            SET SiraNo = @HedefSiraNo
            WHERE GorevId = @GorevId;
        END
        -- 3B) MOVING TO A DIFFERENT COLUMN
        ELSE
        BEGIN
            -- WIP limit check (only required when moving to a different column)
            IF @HedefWipLimiti IS NOT NULL AND @HedefGorevSayisi >= @HedefWipLimiti
                THROW 50001, N'Hedef sütunun WIP (iş) limiti dolu! Görev taşınamadı.', 1;

            -- Close the gap in the source column
            UPDATE dbo.Gorevler
            SET SiraNo = SiraNo - 1
            WHERE SutunId = @EskiSutunId
              AND SiraNo > @EskiSiraNo;

            -- Clamp the target sequence number and open a slot in the target column
            DECLARE @HedefMaxSira INT;
            SELECT @HedefMaxSira = COUNT(*)
            FROM dbo.Gorevler
            WHERE SutunId = @HedefSutunId;

            IF @HedefSiraNo > @HedefMaxSira + 1
                SET @HedefSiraNo = @HedefMaxSira + 1;

            UPDATE dbo.Gorevler
            SET SiraNo = SiraNo + 1
            WHERE SutunId = @HedefSutunId
              AND SiraNo >= @HedefSiraNo;

            -- Place the task into its new column and position (Triggers update counters and audit log)
            UPDATE dbo.Gorevler
            SET
                SutunId = @HedefSutunId,
                SiraNo  = @HedefSiraNo
            WHERE GorevId = @GorevId;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* ============================================================================
   PROJECT  : Kanban Project Task Board (DBMS II)
   DATABASE : VTYS2_253750008
   PART 4   : Seed Data (At Least 10 Rows per Main Table)
   ============================================================================ */

USE VTYS2_253750008;
GO

SET NOCOUNT ON;

/* ----------------------------------------------------------------------------
   1. KULLANICILAR (Users — 10 Rows; 10th user has AktifMi = 0 for inactive tests)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.Kullanicilar (AdSoyad, Eposta, SifreHash, Rol, AktifMi)
VALUES
    (N'Ege Sül',         N'ege.sul@kanbanproje.local',       CAST(HASHBYTES('SHA2_256', N'Ege!2026#1') AS VARBINARY(32)), N'Admin',           1),
    (N'Ahmet Yılmaz',    N'ahmet.yilmaz@kanbanproje.local',  CAST(HASHBYTES('SHA2_256', N'Ahm!2026#2') AS VARBINARY(32)), N'ProjeYoneticisi', 1),
    (N'Zeynep Kaya',     N'zeynep.kaya@kanbanproje.local',   CAST(HASHBYTES('SHA2_256', N'Zey!2026#3') AS VARBINARY(32)), N'ProjeYoneticisi', 1),
    (N'Mert Demir',      N'mert.demir@kanbanproje.local',    CAST(HASHBYTES('SHA2_256', N'Mrt!2026#4') AS VARBINARY(32)), N'Uye',             1),
    (N'Elif Çelik',      N'elif.celik@kanbanproje.local',    CAST(HASHBYTES('SHA2_256', N'Elf!2026#5') AS VARBINARY(32)), N'Uye',             1),
    (N'Burak Şahin',     N'burak.sahin@kanbanproje.local',   CAST(HASHBYTES('SHA2_256', N'Brk!2026#6') AS VARBINARY(32)), N'Uye',             1),
    (N'Selin Aydın',     N'selin.aydin@kanbanproje.local',   CAST(HASHBYTES('SHA2_256', N'Sln!2026#7') AS VARBINARY(32)), N'Uye',             1),
    (N'Caner Özkan',     N'caner.ozkan@kanbanproje.local',   CAST(HASHBYTES('SHA2_256', N'Cnr!2026#8') AS VARBINARY(32)), N'Uye',             1),
    (N'Derya Arslan',    N'derya.arslan@kanbanproje.local',  CAST(HASHBYTES('SHA2_256', N'Dry!2026#9') AS VARBINARY(32)), N'Uye',             1),
    (N'Kaan Yıldız',     N'kaan.yildiz@kanbanproje.local',   CAST(HASHBYTES('SHA2_256', N'Kan!2026#0') AS VARBINARY(32)), N'Uye',             0);
GO

/* ----------------------------------------------------------------------------
   2. PANOLAR (Boards — 10 Rows)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.Panolar (PanoAdi, Aciklama, OlusturanId)
VALUES
    (N'Kurumsal ERP Dönüşümü',       N'Muhasebe, stok ve insan kaynakları modüllerinin geçiş panosu.',  1),
    (N'Mobil Bankacılık v2',         N'iOS ve Android uygulaması yeni tasarım ve güvenlik sprinti.',    2),
    (N'Siber Güvenlik Denetimi',     N'Sızma testi bulguları ve zafiyet kapatma takip panosu.',         1),
    (N'Öğrenci Bilgi Portalı',       N'Ders kaydı, not görüntüleme ve duyuru servisi geliştirme.',      3),
    (N'E-Ticaret Ödeme Altyapısı',   N'3D Secure, sanal POS ve iade akışları geliştirme panosu.',       2),
    (N'Veri Ambarı & BI Raporlama',  N'ETL süreçleri ve yönetici karar destek panoları.',               3),
    (N'DevOps & CI/CD Otomasyonu',   N'Docker, otomatik test ve dağıtım hattı iyileştirmeleri.',        1),
    (N'Müşteri Destek Masası',       N'SLA takibi ve öncelikli teknik destek talepleri.',               2),
    (N'API Gateway Yenileme',        N'Rate limiting, JWT doğrulama ve sürümleme çalışmaları.',         1),
    (N'Dokümantasyon & Eğitim',      N'Teknik kurulum kılavuzları ve ekip içi onboarding görevleri.',   3);
GO

/* ----------------------------------------------------------------------------
   3. SUTUNLAR (Columns — 12 Rows; Board 1's "In Progress" column has WIP=3 and will be filled)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.Sutunlar (PanoId, SutunAdi, SiraNo, WipLimiti)
VALUES
    -- Pano 1 (SutunId: 1..4)
    (1, N'Yapılacak',        1, NULL),
    (1, N'Sürüyor',          2, 3),
    (1, N'Test',             3, 2),
    (1, N'Bitti',            4, NULL),
    -- Pano 2 (SutunId: 5..8)
    (2, N'Yapılacak',        1, NULL),
    (2, N'Sürüyor',          2, 2),
    (2, N'Kod İnceleme',     3, 2),
    (2, N'Bitti',            4, NULL),
    -- Pano 3 (SutunId: 9..10)
    (3, N'Tespit Edilenler', 1, NULL),
    (3, N'Kapatılanlar',     2, NULL),
    -- Pano 4 (SutunId: 11..12)
    (4, N'Analiz',           1, 2),
    (4, N'Yayında',          2, NULL);
GO

/* ----------------------------------------------------------------------------
   4. ETIKETLER (Tags — 10 Rows)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.Etiketler (EtiketAdi, RenkKodu)
VALUES
    (N'Bug',            '#EF4444'),
    (N'Acil',           '#DC2626'),
    (N'Backend',        '#2563EB'),
    (N'Frontend',       '#0EA5E9'),
    (N'Veritabanı',     '#7C3AED'),
    (N'Güvenlik',       '#111827'),
    (N'UI/UX',          '#EC4899'),
    (N'Dokümantasyon',  '#6B7280'),
    (N'Performans',     '#F59E0B'),
    (N'Refactor',       '#10B981');
GO

/* ----------------------------------------------------------------------------
   5. GOREVLER (Tasks — 12 Rows; Trigger counters and GorevLoglari populate automatically)
   SutunId = 2 (WIP=3) is intentionally filled to 3/3 capacity (for THROW 50001 testing).
   ---------------------------------------------------------------------------- */
DECLARE @Bugun DATE = CAST(SYSDATETIME() AS DATE);

INSERT INTO dbo.Gorevler (SutunId, OlusturanId, AtananId, Baslik, Aciklama, Oncelik, SiraNo, SonTarih)
VALUES
    -- SutunId 1: Board 1 / To Do (3 tasks)
    (1, 1, 4,    N'SQL indeks optimizasyonu',        N'Fatura sorgularındaki tablo taramalarını covering index ile gider.',       3, 1, DATEADD(DAY, -4, @Bugun)),
    (1, 2, 5,    N'Rol matrisi dokümantasyonu',      N'Admin, ProjeYoneticisi ve Uye yetkilerini tabloya dök.',                   1, 2, DATEADD(DAY, 10, @Bugun)),
    (1, 1, NULL, N'E-posta bildirim şablonu',        N'Geciken görevler için HTML e-posta tasarımı hazırla.',                     2, 3, NULL),

    -- SutunId 2: Board 1 / In Progress (3 tasks -> WIP 3/3 FULL!)
    (2, 1, 4,    N'Fatura modülü SQL prosedürleri',  N'Aylık kapanış hesaplamalarını T-SQL SP içine taşı.',                       3, 1, DATEADD(DAY, -2, @Bugun)),
    (2, 2, 6,    N'Stok aktarım API uç noktası',     N'Depolar arası transfer için atomik transaction ekle.',                     3, 2, @Bugun),
    (2, 1, 7,    N'Kullanıcı giriş ekranı doğrulama',N'SHA2_256 parola doğrulama ve kilitlenme politikasını uygula.',             2, 3, DATEADD(DAY, 5, @Bugun)),

    -- SutunId 3: Board 1 / Testing (1 task -> WIP 1/2 AVAILABLE)
    (3, 2, 8,    N'Excel dışa aktarım testi',        N'Türkçe karakterlerin UTF-8 çıktıda bozulmadığını doğrula.',                2, 1, DATEADD(DAY, 3, @Bugun)),

    -- SutunId 4: Board 1 / Done (1 task)
    (4, 1, 4,    N'Veritabanı temel şema kurulumu',  N'7 tabloluk 3NF şema ve kısıtlamalar tamamlandı.',                          2, 1, DATEADD(DAY, -10, @Bugun)),

    -- SutunId 5: Board 2 / To Do (1 task)
    (5, 2, 9,    N'Biyometrik giriş akışı',          N'FaceID ve parmak izi oturum yenileme ekranını tasarla.',                   3, 1, DATEADD(DAY, 12, @Bugun)),

    -- SutunId 6: Board 2 / In Progress (1 task -> WIP 1/2)
    (6, 2, 5,    N'QR ile para transferi ekranı',    N'Kamera okuma ve anlık IBAN doğrulama bileşenini yaz.',                     3, 1, @Bugun),

    -- SutunId 9: Board 3 / Reported Issues (1 task)
    (9, 1, 6,    N'SQL Injection tarama raporu',     N'Eski raporlama uç noktalarını parametreli sorguya geçir.',                 3, 1, DATEADD(DAY, -1, @Bugun)),

    -- SutunId 11: Board 4 / Analysis (1 task -> WIP 1/2)
    (11, 3, 7,   N'Ders programı çakışma kuralı',    N'Aynı saatte iki ders seçilmesini engelleyen kuralı netleştir.',            2, 1, DATEADD(DAY, 8, @Bugun));
GO

/* ----------------------------------------------------------------------------
   6. GOREVETIKETLERI (Task Tags — 16 Rows; N:M Relationship Examples)
   ---------------------------------------------------------------------------- */
INSERT INTO dbo.GorevEtiketleri (GorevId, EtiketId)
VALUES
    (1, 5), (1, 9),          -- SQL Index: Database, Performance
    (2, 8),                  -- Role Matrix: Documentation
    (3, 4), (3, 7),          -- Email Template: Frontend, UI/UX
    (4, 3), (4, 5),          -- Invoice SP: Backend, Database
    (5, 2), (5, 3),          -- Stock Transfer: Urgent, Backend
    (6, 3), (6, 6),          -- Login Validation: Backend, Security
    (7, 1),                  -- Excel Test: Bug
    (9, 6), (9, 7),          -- Biometric Login: Security, UI/UX
    (11, 1), (11, 6);        -- SQL Injection: Bug, Security
GO