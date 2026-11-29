-- Category tree as a flat list (ParentId + Depth), in display order.
-- @IncludeInactive = 0 (storefront): only categories that are active and whose parents are all active.
-- LiveProductCount counts live products of approved sellers in the category and all its sub-categories
-- (reads sellers.Sellers for the approval status: public catalogue read, see README).
-- ProductCount (admin) counts all non-deleted products directly in the category.
CREATE OR ALTER PROCEDURE [catalog].[usp_Category_List]
    @IncludeInactive BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Visible TABLE ([Id] INT PRIMARY KEY, [RootPath] VARCHAR (100));

    WITH [Tree] AS
    (
        SELECT c.[Id], CAST(RIGHT('0000' + CAST(c.[SortOrder] AS VARCHAR (10)), 5) + RIGHT('000000' + CAST(c.[Id] AS VARCHAR (10)), 7) AS VARCHAR (100)) AS [Path]
        FROM [catalog].[Categories] c
        WHERE c.[ParentId] IS NULL AND (@IncludeInactive = 1 OR c.[IsActive] = 1)
        UNION ALL
        SELECT c.[Id], CAST(t.[Path] + RIGHT('0000' + CAST(c.[SortOrder] AS VARCHAR (10)), 5) + RIGHT('000000' + CAST(c.[Id] AS VARCHAR (10)), 7) AS VARCHAR (100))
        FROM [catalog].[Categories] c
        JOIN [Tree] t ON t.[Id] = c.[ParentId]
        WHERE @IncludeInactive = 1 OR c.[IsActive] = 1
    )
    INSERT INTO @Visible ([Id], [RootPath])
    SELECT [Id], [Path] FROM [Tree];

    -- Live products per category (direct), then rolled up to every ancestor through the path.
    DECLARE @Direct TABLE ([CategoryId] INT PRIMARY KEY, [Live] INT, [Total] INT);

    INSERT INTO @Direct ([CategoryId], [Live], [Total])
    SELECT p.[CategoryId],
           SUM(CASE WHEN p.[Status] = 3 AND s.[Status] = 5 THEN 1 ELSE 0 END),
           COUNT(*)
    FROM [catalog].[Products] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE p.[IsDeleted] = 0
    GROUP BY p.[CategoryId];

    SELECT
        c.[Id], c.[ParentId], c.[Name], c.[Slug], c.[Description], c.[IconKey], c.[ImageUrl], c.[Colour], c.[Depth],
        c.[SortOrder], c.[IsActive], c.[CommissionPercent], c.[DefaultHsnCode], c.[DefaultGstRate],
        CAST(CASE WHEN EXISTS (SELECT 1 FROM [catalog].[Categories] ch WHERE ch.[ParentId] = c.[Id]) THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        ISNULL((SELECT SUM(d.[Live]) FROM @Visible v2 JOIN @Direct d ON d.[CategoryId] = v2.[Id] WHERE v2.[RootPath] LIKE v.[RootPath] + '%'), 0) AS [LiveProductCount],
        ISNULL((SELECT d.[Total] FROM @Direct d WHERE d.[CategoryId] = c.[Id]), 0) AS [ProductCount],
        c.[UpdatedAt], c.[RowVer]
    FROM @Visible v
    JOIN [catalog].[Categories] c ON c.[Id] = v.[Id]
    ORDER BY v.[RootPath];
END
GO
