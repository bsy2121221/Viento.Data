-- Category tree (up to 3 levels: Depth 0 = top level, 1, 2). Products are listed in leaf categories only.
-- CommissionPercent / DefaultHsnCode / DefaultGstRate are defaults used by Finance (Phase 7) and the product form.
-- IconKey is one of the storefront icon keys (shirt, sparkles, wrench ...). Colour is a #RRGGBB accent.
CREATE TABLE [catalog].[Categories]
(
    [Id]                INT             IDENTITY (1, 1) NOT NULL,
    [ParentId]          INT             NULL,
    [Name]              NVARCHAR (100)  NOT NULL,
    [Slug]              VARCHAR (120)   NOT NULL,
    [Description]       NVARCHAR (500)  NULL,
    [IconKey]           VARCHAR (30)    NULL,
    [ImageUrl]          NVARCHAR (500)  NULL,
    [Colour]            CHAR (7)        NULL,
    [Depth]             TINYINT         NOT NULL CONSTRAINT [DF_Categories_Depth] DEFAULT (0),
    [SortOrder]         INT             NOT NULL CONSTRAINT [DF_Categories_SortOrder] DEFAULT (0),
    [IsActive]          BIT             NOT NULL CONSTRAINT [DF_Categories_IsActive] DEFAULT (1),
    [CommissionPercent] DECIMAL (5, 2)  NULL,
    [DefaultHsnCode]    VARCHAR (8)     NULL,
    [DefaultGstRate]    DECIMAL (5, 2)  NULL,
    [CreatedAt]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Categories_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]         BIGINT          NULL,
    [UpdatedAt]         DATETIME2 (3)   NULL,
    [UpdatedBy]         BIGINT          NULL,
    [RowVer]            ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Categories] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Categories_Parent] FOREIGN KEY ([ParentId]) REFERENCES [catalog].[Categories] ([Id]),
    CONSTRAINT [UQ_Categories_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
    CONSTRAINT [CK_Categories_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%'),
    CONSTRAINT [CK_Categories_Depth] CHECK ([Depth] BETWEEN 0 AND 2),
    CONSTRAINT [CK_Categories_Colour] CHECK ([Colour] IS NULL OR [Colour] LIKE '#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'),
    CONSTRAINT [CK_Categories_Commission] CHECK ([CommissionPercent] IS NULL OR [CommissionPercent] BETWEEN 0 AND 50),
    CONSTRAINT [CK_Categories_GstRate] CHECK ([DefaultGstRate] IS NULL OR [DefaultGstRate] BETWEEN 0 AND 40)
);
GO

CREATE NONCLUSTERED INDEX [IX_Categories_Parent]
    ON [catalog].[Categories] ([ParentId] ASC, [SortOrder] ASC)
    INCLUDE ([Name], [Slug], [IsActive]);
GO
