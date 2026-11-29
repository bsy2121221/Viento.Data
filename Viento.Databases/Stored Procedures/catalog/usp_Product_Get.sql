-- One product with everything needed to show or edit it. Look up by @ProductId or @Slug.
--   @PublicOnly = 1 (storefront): only a live product of an approved seller in an active category tree.
--   @SellerId set (seller panel): only that seller's product, any status.
--   Neither (admin): any non-deleted product.
-- Result sets: (1) product, (2) variants with stock, (3) variant option values, (4) images, (5) specs,
-- (6) highlights, (7) product attribute values, (8) status history (empty when @PublicOnly = 1).
-- Reads sellers.Sellers (store name, approval) and inventory.Stock (availability) for display: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Get]
    @ProductId  BIGINT        = NULL,
    @Slug       VARCHAR (160) = NULL,
    @SellerId   BIGINT        = NULL,
    @PublicOnly BIT           = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT;

    SELECT @Id = p.[Id]
    FROM [catalog].[Products] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE p.[IsDeleted] = 0
      AND ((@ProductId IS NOT NULL AND p.[Id] = @ProductId) OR (@ProductId IS NULL AND p.[Slug] = LOWER(@Slug)))
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@PublicOnly = 0 OR (p.[Status] = 3 AND s.[Status] = 5));

    -- Storefront: every category up the tree must be active.
    IF @Id IS NOT NULL AND @PublicOnly = 1
    BEGIN
        DECLARE @CategoryId INT = (SELECT [CategoryId] FROM [catalog].[Products] WHERE [Id] = @Id);
        WITH [Up] AS
        (
            SELECT [Id], [ParentId], [IsActive] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
            UNION ALL
            SELECT c.[Id], c.[ParentId], c.[IsActive] FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
        )
        SELECT @Id = CASE WHEN EXISTS (SELECT 1 FROM [Up] WHERE [IsActive] = 0) THEN NULL ELSE @Id END;
    END

    SELECT
        p.[Id], p.[ProductCode], p.[SellerId], p.[CategoryId], p.[BrandId], p.[Name], p.[Slug], p.[ShortDescription],
        p.[Description], p.[HsnCode], p.[GstRate], p.[Status], p.[ReturnPolicyDays], p.[IsCodAllowed], p.[IsFeatured],
        p.[ImageNote], p.[AvgRating], p.[RatingCount], p.[MinPrice], p.[MinPriceMrp], p.[MaxDiscountPercent],
        p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ReviewNote], p.[SubmittedAt], p.[ApprovedAt],
        p.[CreatedAt], p.[UpdatedAt], p.[RowVer],
        c.[Name] AS [CategoryName], c.[Slug] AS [CategorySlug],
        b.[Name] AS [BrandName], b.[Slug] AS [BrandSlug],
        s.[StoreName] AS [SellerName], s.[Slug] AS [SellerSlug], s.[SellerCode], s.[IsOfficialStore], s.[Status] AS [SellerStatus]
    FROM [catalog].[Products] p
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    WHERE p.[Id] = @Id;

    SELECT pv.[Id], pv.[Sku], pv.[VariantText], pv.[Mrp], pv.[SellingPrice], pv.[WeightGrams], pv.[LengthCm],
           pv.[BreadthCm], pv.[HeightCm], pv.[SortOrder], pv.[IsActive], pv.[RowVer],
           ISNULL(st.[OnHand], 0) AS [OnHand], ISNULL(st.[Reserved], 0) AS [Reserved], ISNULL(st.[Available], 0) AS [Available],
           ISNULL(st.[LowStockThreshold], 5) AS [LowStockThreshold]
    FROM [catalog].[ProductVariants] pv
    LEFT JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
    WHERE pv.[ProductId] = @Id AND pv.[IsDeleted] = 0 AND (@PublicOnly = 0 OR pv.[IsActive] = 1)
    ORDER BY pv.[SortOrder], pv.[Id];

    SELECT vav.[VariantId], vav.[AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], a.[InputType],
           vav.[AttributeValueId], av.[Value], av.[ColourHex], a.[SortOrder] AS [AttributeSortOrder], av.[SortOrder] AS [ValueSortOrder]
    FROM [catalog].[VariantAttributeValues] vav
    JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
    JOIN [catalog].[Attributes] a ON a.[Id] = vav.[AttributeId]
    JOIN [catalog].[AttributeValues] av ON av.[Id] = vav.[AttributeValueId]
    WHERE pv.[ProductId] = @Id AND pv.[IsDeleted] = 0 AND (@PublicOnly = 0 OR pv.[IsActive] = 1)
    ORDER BY a.[SortOrder], av.[SortOrder];

    SELECT pi.[Id], pi.[AttributeValueId], pi.[Url], pi.[AltText], pi.[SortOrder]
    FROM [catalog].[ProductImages] pi
    WHERE pi.[ProductId] = @Id
    ORDER BY pi.[SortOrder], pi.[Id];

    SELECT ps.[Label], ps.[Value], ps.[SortOrder]
    FROM [catalog].[ProductSpecs] ps
    WHERE ps.[ProductId] = @Id
    ORDER BY ps.[SortOrder], ps.[Id];

    SELECT ph.[Text], ph.[SortOrder]
    FROM [catalog].[ProductHighlights] ph
    WHERE ph.[ProductId] = @Id
    ORDER BY ph.[SortOrder], ph.[Id];

    SELECT pav.[AttributeId], a.[Code] AS [AttributeCode], a.[Name] AS [AttributeName], pav.[AttributeValueId], av.[Value], av.[ColourHex]
    FROM [catalog].[ProductAttributeValues] pav
    JOIN [catalog].[Attributes] a ON a.[Id] = pav.[AttributeId]
    JOIN [catalog].[AttributeValues] av ON av.[Id] = pav.[AttributeValueId]
    WHERE pav.[ProductId] = @Id
    ORDER BY a.[SortOrder], av.[SortOrder];

    SELECT h.[FromStatus], h.[ToStatus], h.[Reason], h.[ByUserId], h.[At]
    FROM [catalog].[ProductStatusHistory] h
    WHERE h.[ProductId] = @Id AND @PublicOnly = 0
    ORDER BY h.[At] DESC, h.[Id] DESC;
END
GO
