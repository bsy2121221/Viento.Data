-- Static pages: About, Terms, Privacy, Returns, Shipping, FAQ and any page the admin adds. Body is Markdown (headings,
-- paragraphs, lists, bold/italic, links, images); the storefront renders it without raw HTML.
-- PageGroup: 'info' (about), 'policy' (listed in the policies side menu at /policies/{slug}), 'help' (FAQ / help centre).
-- IsSystem pages are linked from the site footer: they cannot be deleted and their slug cannot change.
CREATE TABLE [content].[CmsPages]
(
    [Id]              INT             IDENTITY (1, 1) NOT NULL,
    [Slug]            VARCHAR (80)    NOT NULL,
    [Title]           NVARCHAR (150)  NOT NULL,
    [MetaDescription] NVARCHAR (300)  NULL,
    [Body]            NVARCHAR (MAX)  NOT NULL,
    [PageGroup]       VARCHAR (20)    NOT NULL CONSTRAINT [DF_CmsPages_PageGroup] DEFAULT ('info'),
    [SortOrder]       INT             NOT NULL CONSTRAINT [DF_CmsPages_SortOrder] DEFAULT (0),
    [IsPublished]     BIT             NOT NULL CONSTRAINT [DF_CmsPages_IsPublished] DEFAULT (0),
    [IsSystem]        BIT             NOT NULL CONSTRAINT [DF_CmsPages_IsSystem] DEFAULT (0),
    [PublishedAt]     DATETIME2 (3)   NULL,
    [CreatedAt]       DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CmsPages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]       BIGINT          NULL,
    [UpdatedAt]       DATETIME2 (3)   NULL,
    [UpdatedBy]       BIGINT          NULL,
    [RowVer]          ROWVERSION      NOT NULL,
    CONSTRAINT [PK_CmsPages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_CmsPages_Slug] UNIQUE NONCLUSTERED ([Slug] ASC),
    CONSTRAINT [CK_CmsPages_Slug] CHECK ([Slug] NOT LIKE '%[^a-z0-9-]%' AND LEN([Slug]) >= 2),
    CONSTRAINT [CK_CmsPages_PageGroup] CHECK ([PageGroup] IN ('info', 'policy', 'help'))
);
GO
