-- Promotional banners shown on the storefront. Placement says where: 'home.hero' (main banner at the top of the home
-- page), 'home.promo' (the pair of promotional banners), 'home.feature' (wide product feature banner), or any other
-- lower-case code a home section points at. Only active banners inside their schedule (StartsAt/EndsAt, UTC) are shown.
-- Title: '|' starts a new line. {maxDiscount} is replaced by the biggest live discount; AltTitle is shown instead when
-- the title uses {maxDiscount} and nothing is discounted. Subtitle allows **bold**.
-- ImageUrl / LinkUrl: a site path ('/images/...', '/collections/...') or an absolute http(s) URL (uploaded images).
-- Theme: 'dark' (navy), 'light' (warm cream), 'photo' (full-bleed photo with dark overlay), 'cutout' (cut-out image on a
-- warm backdrop). PriceSource shows a live price: 'category:<slug>' (cheapest product) or 'product:<slug>'.
CREATE TABLE [content].[Banners]
(
    [Id]               INT             IDENTITY (1, 1) NOT NULL,
    [Placement]        VARCHAR (40)    NOT NULL,
    [Name]             NVARCHAR (100)  NOT NULL,
    [Eyebrow]          NVARCHAR (80)   NULL,
    [Title]            NVARCHAR (150)  NOT NULL,
    [AltTitle]         NVARCHAR (150)  NULL,
    [Subtitle]         NVARCHAR (400)  NULL,
    [ImageUrl]         NVARCHAR (500)  NULL,
    [MobileImageUrl]   NVARCHAR (500)  NULL,
    [ImageAlt]         NVARCHAR (200)  NULL,
    [LinkUrl]          NVARCHAR (500)  NULL,
    [CtaText]          NVARCHAR (60)   NULL,
    [SecondaryLinkUrl] NVARCHAR (500)  NULL,
    [SecondaryCtaText] NVARCHAR (60)   NULL,
    [Theme]            VARCHAR (20)    NOT NULL CONSTRAINT [DF_Banners_Theme] DEFAULT ('dark'),
    [AccentColour]     CHAR (7)        NULL,
    [PriceSource]      VARCHAR (160)   NULL,
    [SortOrder]        INT             NOT NULL CONSTRAINT [DF_Banners_SortOrder] DEFAULT (0),
    [StartsAt]         DATETIME2 (3)   NULL,
    [EndsAt]           DATETIME2 (3)   NULL,
    [IsActive]         BIT             NOT NULL CONSTRAINT [DF_Banners_IsActive] DEFAULT (1),
    [CreatedAt]        DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Banners_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]        BIGINT          NULL,
    [UpdatedAt]        DATETIME2 (3)   NULL,
    [UpdatedBy]        BIGINT          NULL,
    [RowVer]           ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Banners] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_Banners_Theme] CHECK ([Theme] IN ('dark', 'light', 'photo', 'cutout')),
    CONSTRAINT [CK_Banners_Placement] CHECK ([Placement] NOT LIKE '%[^a-z0-9._-]%' AND LEN([Placement]) >= 3),
    CONSTRAINT [CK_Banners_AccentColour] CHECK ([AccentColour] IS NULL OR [AccentColour] LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'),
    CONSTRAINT [CK_Banners_Schedule] CHECK ([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt] > [StartsAt])
);
GO

CREATE NONCLUSTERED INDEX [IX_Banners_Placement]
    ON [content].[Banners] ([Placement] ASC, [SortOrder] ASC)
    INCLUDE ([IsActive], [StartsAt], [EndsAt]);
GO
