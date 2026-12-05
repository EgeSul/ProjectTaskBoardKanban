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