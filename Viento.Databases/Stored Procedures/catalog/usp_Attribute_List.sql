-- All attributes, then all their values (two result sets). @IncludeInactive = 0 hides retired attributes and values.
CREATE OR ALTER PROCEDURE [catalog].[usp_Attribute_List]
    @IncludeInactive BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    SELECT a.[Id], a.[Code], a.[Name], a.[InputType], a.[IsVariantAxis], a.[IsFilterable], a.[SortOrder], a.[IsActive],
           a.[UpdatedAt], a.[RowVer],
           (SELECT COUNT(*) FROM [catalog].[CategoryAttributes] ca WHERE ca.[AttributeId] = a.[Id]) AS [CategoryCount]
    FROM [catalog].[Attributes] a
    WHERE @IncludeInactive = 1 OR a.[IsActive] = 1
    ORDER BY a.[SortOrder], a.[Name];

    SELECT v.[Id], v.[AttributeId], v.[Value], v.[Slug], v.[ColourHex], v.[SortOrder], v.[IsActive]
    FROM [catalog].[AttributeValues] v
    JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE @IncludeInactive = 1 OR (a.[IsActive] = 1 AND v.[IsActive] = 1)
    ORDER BY v.[AttributeId], v.[SortOrder], v.[Value];
END
GO
