-- One home section with all its items (admin). Results: 1 section (no row when not found), 2 items.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Get]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id], s.[Page], s.[Type], s.[Name], s.[Eyebrow], s.[Title], s.[Subtitle], s.[Body], s.[LinkUrl], s.[LinkText],
           s.[Placement], s.[SourceRule], s.[SortOrder], s.[IsActive], s.[StartsAt], s.[EndsAt], s.[CreatedAt], s.[UpdatedAt],
           s.[RowVer],
           (SELECT COUNT(*) FROM [content].[HomeSectionItems] i WHERE i.[SectionId] = s.[Id]) AS [ItemCount]
    FROM [content].[HomeSections] s
    WHERE s.[Id] = @Id;

    SELECT i.[Id], i.[SectionId], i.[ItemType], i.[Title], i.[Subtitle], i.[Body], i.[ImageUrl], i.[ImageAlt], i.[LinkUrl],
           i.[CtaText], i.[IconKey], i.[Colour], i.[Variant], i.[SortOrder], i.[IsActive]
    FROM [content].[HomeSectionItems] i
    WHERE i.[SectionId] = @Id
    ORDER BY i.[SortOrder], i.[Id];
END
GO
