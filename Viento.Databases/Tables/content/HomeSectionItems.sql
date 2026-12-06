-- The entries inside a home section: tiles, testimonials, perks, specs, chips, contact cards, trust icons, hero scene
-- pictures. Saved together with their section (the list is replaced on every save).
-- ItemType: 'tile', 'scene', 'testimonial', 'perk', 'spec', 'chip', 'contact', 'trust', 'link'.
-- IconKey: a name from the storefront's icon list (e.g. 'truck', 'badge-check'). Variant: drawing option ('cover',
-- 'contain'). Colour: '#rrggbb'.
CREATE TABLE [content].[HomeSectionItems]
(
    [Id]        INT             IDENTITY (1, 1) NOT NULL,
    [SectionId] INT             NOT NULL,
    [ItemType]  VARCHAR (20)    NOT NULL,
    [Title]     NVARCHAR (150)  NULL,
    [Subtitle]  NVARCHAR (300)  NULL,
    [Body]      NVARCHAR (1000) NULL,
    [ImageUrl]  NVARCHAR (500)  NULL,
    [ImageAlt]  NVARCHAR (200)  NULL,
    [LinkUrl]   NVARCHAR (500)  NULL,
    [CtaText]   NVARCHAR (60)   NULL,
    [IconKey]   VARCHAR (40)    NULL,
    [Colour]    CHAR (7)        NULL,
    [Variant]   VARCHAR (20)    NULL,
    [SortOrder] INT             NOT NULL CONSTRAINT [DF_HomeSectionItems_SortOrder] DEFAULT (0),
    [IsActive]  BIT             NOT NULL CONSTRAINT [DF_HomeSectionItems_IsActive] DEFAULT (1),
    [CreatedAt] DATETIME2 (3)   NOT NULL CONSTRAINT [DF_HomeSectionItems_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_HomeSectionItems] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_HomeSectionItems_HomeSections] FOREIGN KEY ([SectionId]) REFERENCES [content].[HomeSections] ([Id]) ON DELETE CASCADE,
    CONSTRAINT [CK_HomeSectionItems_ItemType] CHECK ([ItemType] IN ('tile', 'scene', 'testimonial', 'perk', 'spec', 'chip', 'contact', 'trust', 'link')),
    CONSTRAINT [CK_HomeSectionItems_Colour] CHECK ([Colour] IS NULL OR [Colour] LIKE '#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]')
);
GO

CREATE NONCLUSTERED INDEX [IX_HomeSectionItems_Section]
    ON [content].[HomeSectionItems] ([SectionId] ASC, [SortOrder] ASC);
GO
