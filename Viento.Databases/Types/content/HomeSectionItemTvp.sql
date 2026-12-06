-- The items of a home section, saved with it (content.usp_HomeSection_Save replaces the section's item list).
CREATE TYPE [content].[HomeSectionItemTvp] AS TABLE
(
    [SortOrder] INT             NOT NULL,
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
    [IsActive]  BIT             NOT NULL,
    PRIMARY KEY ([SortOrder])
);
GO
