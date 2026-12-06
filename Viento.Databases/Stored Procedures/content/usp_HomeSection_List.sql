-- The sections of a page in display order, then their items.
-- Storefront: @ActiveAt = now (UTC): only active sections inside their schedule, and only their active items.
-- Admin: @ActiveAt NULL: every section and item.
-- Results: 1 sections, 2 items (SectionId, SortOrder).
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_List]
    @Page     VARCHAR (30)  = 'home',
    @ActiveAt DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Sections TABLE ([Id] INT PRIMARY KEY);

    INSERT INTO @Sections ([Id])
    SELECT s.[Id]
    FROM [content].[HomeSections] s
    WHERE s.[Page] = @Page
      AND (@ActiveAt IS NULL OR (s.[IsActive] = 1
                                 AND (s.[StartsAt] IS NULL OR s.[StartsAt] <= @ActiveAt)
                                 AND (s.[EndsAt] IS NULL OR s.[EndsAt] > @ActiveAt)));

    SELECT s.[Id], s.[Page], s.[Type], s.[Name], s.[Eyebrow], s.[Title], s.[Subtitle], s.[Body], s.[LinkUrl], s.[LinkText],
           s.[Placement], s.[SourceRule], s.[SortOrder], s.[IsActive], s.[StartsAt], s.[EndsAt], s.[CreatedAt], s.[UpdatedAt],
           s.[RowVer],
           (SELECT COUNT(*) FROM [content].[HomeSectionItems] i WHERE i.[SectionId] = s.[Id]) AS [ItemCount]
    FROM [content].[HomeSections] s
    JOIN @Sections f ON f.[Id] = s.[Id]
    ORDER BY s.[SortOrder], s.[Id];

    SELECT i.[Id], i.[SectionId], i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl],
           i.[CtaText], i.[IconKey], i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive]
    FROM [content].[HomeSectionItems] i
    JOIN @Sections f ON f.[Id] = i.[SectionId]
    WHERE (@ActiveAt IS NULL OR i.[IsActive] = 1)
    ORDER BY i.[SectionId], i.[SortOrder], i.[Id];
END
GO
