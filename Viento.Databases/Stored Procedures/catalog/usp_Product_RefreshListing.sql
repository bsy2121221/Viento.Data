-- Recomputes the listing copy on catalog.Products (cheapest active variant, MRP, best discount, variant count,
-- primary image and the search text) after variants, prices or images change. Called by the other procedures.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_RefreshListing]
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Values NVARCHAR (1000), @Skus NVARCHAR (800);

    SELECT @Values = STRING_AGG(CAST(x.[Value] AS NVARCHAR (MAX)), N' ')
    FROM
    (
        SELECT av.[Value]
        FROM [catalog].[ProductVariants] pv
        JOIN [catalog].[VariantAttributeValues] vav ON vav.[VariantId] = pv.[Id]
        JOIN [catalog].[AttributeValues] av ON av.[Id] = vav.[AttributeValueId]
        WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        UNION
        SELECT av.[Value]
        FROM [catalog].[ProductAttributeValues] pav
        JOIN [catalog].[AttributeValues] av ON av.[Id] = pav.[AttributeValueId]
        WHERE pav.[ProductId] = @ProductId
    ) x;

    SELECT @Skus = STRING_AGG(CAST(pv.[Sku] AS NVARCHAR (MAX)), N' ')
    FROM [catalog].[ProductVariants] pv
    WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0;

    UPDATE p
    SET [MinPrice]           = dv.[SellingPrice],
        [MinPriceMrp]        = dv.[Mrp],
        [DefaultVariantId]   = dv.[Id],
        [VariantCount]       = ISNULL(agg.[VariantCount], 0),
        [MaxDiscountPercent] = ISNULL(agg.[MaxDiscount], 0),
        [PrimaryImageUrl]    = img.[Url],
        [SearchText]         = LEFT(LOWER(CONCAT_WS(N' ', p.[Name], b.[Name], c.[Name], c1.[Name], c2.[Name], p.[ProductCode], @Values, @Skus)), 2000)
    FROM [catalog].[Products] p
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    LEFT JOIN [catalog].[Categories] c1 ON c1.[Id] = c.[ParentId]
    LEFT JOIN [catalog].[Categories] c2 ON c2.[Id] = c1.[ParentId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    OUTER APPLY
    (
        SELECT TOP (1) pv.[Id], pv.[SellingPrice], pv.[Mrp]
        FROM [catalog].[ProductVariants] pv
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
        ORDER BY pv.[SellingPrice], pv.[SortOrder], pv.[Id]
    ) dv
    OUTER APPLY
    (
        SELECT COUNT(*) AS [VariantCount],
               MAX(CAST(FLOOR((pv.[Mrp] - pv.[SellingPrice]) * 100 / pv.[Mrp]) AS TINYINT)) AS [MaxDiscount]
        FROM [catalog].[ProductVariants] pv
        WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1
    ) agg
    OUTER APPLY
    (
        SELECT TOP (1) pi.[Url]
        FROM [catalog].[ProductImages] pi
        WHERE pi.[ProductId] = p.[Id]
        ORDER BY pi.[SortOrder], pi.[Id]
    ) img
    WHERE p.[Id] = @ProductId;
END
GO
