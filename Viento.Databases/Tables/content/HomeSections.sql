-- The blocks of the home page, in SortOrder. Page is 'home' for now (other landing pages can reuse the table later).
-- Type decides how the storefront draws the block:
--   'hero'           main banner(s) from Placement; 'scene' items are the cut-out pictures (up to 3) and quick links
--   'category_strip' every top-level category; Title may contain {categoryCount}
--   'category_tiles' 'tile' items (picture, title, button text, link; Variant 'contain' = cut-out picture)
--   'product_row'    a short product row from SourceRule
--   'banner_pair'    the banners of Placement side by side
--   'product_tabs'   best deals / one tab per category / new arrivals (SourceRule.limit)
--   'feature_banner' one wide banner from Placement, with 'spec' and 'chip' items (Subtitle = the chips heading)
--   'product_feed'   endless product grid from SourceRule
--   'seller_cta'     "sell on VIENTo" call-to-action with 'perk' items; Subtitle may contain {sellerCount}
--   'testimonials'   'testimonial' items (Title = name, Subtitle = who, Body = quote)
--   'promise'        'perk' items
--   'support'        'contact' items (Body may contain {{setting.key}}, e.g. {{support.email}})
--   'trust_bar'      'trust' items (icon, title, text, colour)
--   'rich_text'      Body as Markdown
-- SourceRule (JSON, product blocks): {"featured":true,"sort":"newest","category":"home-kitchen","inStock":true,
-- "limit":6,"pageSize":24,"showMaxDiscount":true}. Unknown keys are ignored.
CREATE TABLE [content].[HomeSections]
(
    [Id]         INT             IDENTITY (1, 1) NOT NULL,
    [Page]       VARCHAR (30)    NOT NULL CONSTRAINT [DF_HomeSections_Page] DEFAULT ('home'),
    [Type]       VARCHAR (30)    NOT NULL,
    [Name]       NVARCHAR (100)  NOT NULL,
    [Eyebrow]    NVARCHAR (80)   NULL,
    [Title]      NVARCHAR (200)  NULL,
    [Subtitle]   NVARCHAR (400)  NULL,
    [Body]       NVARCHAR (MAX)  NULL,
    [LinkUrl]    NVARCHAR (500)  NULL,
    [LinkText]   NVARCHAR (60)   NULL,
    [Placement]  VARCHAR (40)    NULL,
    [SourceRule] NVARCHAR (1000) NULL,
    [SortOrder]  INT             NOT NULL CONSTRAINT [DF_HomeSections_SortOrder] DEFAULT (0),
    [IsActive]   BIT             NOT NULL CONSTRAINT [DF_HomeSections_IsActive] DEFAULT (1),
    [StartsAt]   DATETIME2 (3)   NULL,
    [EndsAt]     DATETIME2 (3)   NULL,
    [CreatedAt]  DATETIME2 (3)   NOT NULL CONSTRAINT [DF_HomeSections_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]  BIGINT          NULL,
    [UpdatedAt]  DATETIME2 (3)   NULL,
    [UpdatedBy]  BIGINT          NULL,
    [RowVer]     ROWVERSION      NOT NULL,
    CONSTRAINT [PK_HomeSections] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_HomeSections_Type] CHECK ([Type] IN ('hero', 'category_strip', 'category_tiles', 'product_row', 'banner_pair',
        'product_tabs', 'feature_banner', 'product_feed', 'seller_cta', 'testimonials', 'promise', 'support', 'trust_bar', 'rich_text')),
    CONSTRAINT [CK_HomeSections_SourceRule] CHECK ([SourceRule] IS NULL OR ISJSON([SourceRule]) = 1),
    CONSTRAINT [CK_HomeSections_Schedule] CHECK ([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt] > [StartsAt])
);
GO

CREATE NONCLUSTERED INDEX [IX_HomeSections_Page]
    ON [content].[HomeSections] ([Page] ASC, [SortOrder] ASC);
GO
