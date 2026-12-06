-- One CMS page with its body, by id or slug. @PublishedOnly = 1 (storefront) hides unpublished pages.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Get]
    @Id            INT          = NULL,
    @Slug          VARCHAR (80) = NULL,
    @PublishedOnly BIT          = 1
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[Slug], p.[Title], p.[MetaDescription], p.[Body], p.[PageGroup], p.[SortOrder], p.[IsPublished], p.[IsSystem],
           p.[PublishedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer]
    FROM [content].[CmsPages] p
    WHERE ((@Id IS NOT NULL AND p.[Id] = @Id) OR (@Id IS NULL AND p.[Slug] = @Slug))
      AND (@PublishedOnly = 0 OR p.[IsPublished] = 1);
END
GO
