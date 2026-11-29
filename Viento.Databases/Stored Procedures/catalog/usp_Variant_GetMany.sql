-- Current details of the given variants (for the cart and, later, checkout): price, stock and whether the variant can
-- be bought right now (live product of an approved seller, active variant). Unknown ids are simply not returned.
-- Reads sellers.Sellers and inventory.Stock: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Variant_GetMany]
    @VariantIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT pv.[Id] AS [VariantId], pv.[ProductId], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[WeightGrams],
           p.[ProductCode], p.[Name] AS [ProductName], p.[Slug] AS [ProductSlug], p.[CategoryId], p.[IsCodAllowed],
           p.[ReturnPolicyDays], p.[GstRate], p.[HsnCode],
           ISNULL(img.[Url], p.[PrimaryImageUrl]) AS [ImageUrl],
           p.[SellerId], s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug],
           ISNULL(st.[Available], 0) AS [Available],
           CAST(CASE WHEN p.[Status] = 3 AND p.[IsDeleted] = 0 AND s.[Status] = 5 AND pv.[IsActive] = 1 AND pv.[IsDeleted] = 0
                     THEN 1 ELSE 0 END AS BIT) AS [IsPurchasable]
    FROM @VariantIds i
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = i.[Id]
    JOIN [catalog].[Products] p ON p.[Id] = pv.[ProductId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
    OUTER APPLY
    (
        -- A photo for the variant's colour, if there is one.
        SELECT TOP (1) pi.[Url]
        FROM [catalog].[ProductImages] pi
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id] AND vav.[AttributeValueId] = pi.[AttributeValueId]
        WHERE pi.[ProductId] = p.[Id]
        ORDER BY pi.[SortOrder], pi.[Id]
    ) img
    ORDER BY i.[Ordinal];
END
GO
