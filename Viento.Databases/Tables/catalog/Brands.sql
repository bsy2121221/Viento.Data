-- Brands, managed by the admin. A product may have no brand (unbranded or handmade).
CREATE TABLE [catalog].[Brands]
(
    [Id]        INT            IDENTITY (1, 1) NOT NULL,
    [Name]      NVARCHAR (100) NOT NULL,
    [Slug]      VARCHAR (120)  NOT NULL,
    [LogoUrl]   NVARCHAR (500) NULL,
    [IsActive]  BIT            NOT NULL CONSTRAINT [DF_Brands_IsActive] DEFAULT (1),
    [CreatedAt] DATETIME2 (3)  NOT NULL CONSTRAINT [DF_Brands_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] BIGINT         NULL,
    [UpdatedAt] DATETIME2 (3)  NULL,
    [UpdatedBy] BIGINT         NULL,
    [RowVer]    ROWVERSION     NOT NULL,
    CONSTRAINT [PK_Brands] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_Brands_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
    CONSTRAINT [UQ_Brands_Name] UNIQUE NONCLUSTERED ([Name] ASC),
    CONSTRAINT [CK_Brands_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%')
);
GO
