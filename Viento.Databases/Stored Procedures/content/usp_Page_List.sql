-- CMS pages without their body, ordered by group and SortOrder. Storefront: @PublishedOnly = 1. @PageGroup filters
-- one group ('info', 'policy', 'help').
CREATE OR ALTER PROCEDURE [content].[usp_Page_List]
    @PublishedOnly BIT         = 1,
    @PageGroup     VARCHAR (20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[Slug], p.[Title], p.[MetaDescription], p.[PageGroup], p.[SortOrder], p.[IsPublished], p.[IsSystem],
           p.[PublishedAt], p.[CreatedAt], p.[UpdatedAt], p.[RowVer]
    FROM [content].[CmsPages] p
    WHERE (@PublishedOnly = 0 OR p.[IsPublished] = 1)
      AND (@PageGroup IS NULL OR p.[PageGroup] = @PageGroup)
    ORDER BY p.[PageGroup], p.[SortOrder], p.[Title];
END
GO
