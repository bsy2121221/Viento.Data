-- Attributes that apply to a category: its own plus those inherited from its parents (the nearest mapping wins
-- for IsRequired / SortOrder). Two result sets: attributes, then their active values.
-- InheritedFromCategoryId is NULL when the mapping is on the category itself.
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_GetAttributes]
    @CategoryId INT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;

    DECLARE @Effective TABLE ([AttributeId] INT PRIMARY KEY, [IsRequired] BIT, [SortOrder] INT, [FromCategoryId] INT);

    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ca.[SortOrder], u.[Id] AS [FromCategoryId],
               ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u
        JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Effective ([AttributeId], [IsRequired], [SortOrder], [FromCategoryId])
    SELECT [AttributeId], [IsRequired], [SortOrder], [FromCategoryId] FROM [Ranked] WHERE [Rn] = 1;

    SELECT a.[Id], a.[Code], a.[Name], a.[InputType], a.[IsVariantAxis], a.[IsFilterable], e.[IsRequired], e.[SortOrder],
           NULLIF(e.[FromCategoryId], @CategoryId) AS [InheritedFromCategoryId]
    FROM @Effective e
    JOIN [catalog].[Attributes] a ON a.[Id] = e.[AttributeId]
    WHERE a.[IsActive] = 1
    ORDER BY e.[SortOrder], a.[SortOrder], a.[Name];

    SELECT v.[Id], v.[AttributeId], v.[Value], v.[Slug], v.[ColourHex], v.[SortOrder]
    FROM @Effective e
    JOIN [catalog].[Attributes] a ON a.[Id] = e.[AttributeId] AND a.[IsActive] = 1
    JOIN [catalog].[AttributeValues] v ON v.[AttributeId] = e.[AttributeId]
    WHERE v.[IsActive] = 1
    ORDER BY v.[AttributeId], v.[SortOrder], v.[Value];
END
GO
