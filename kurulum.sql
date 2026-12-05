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