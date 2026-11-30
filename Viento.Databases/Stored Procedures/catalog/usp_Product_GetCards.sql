-- Product cards for the given ids, in the given order (wishlist, recently viewed). Only products a buyer can see now
-- (live, approved seller, active category) are returned; others are skipped.
-- Reads sellers.Sellers and inventory.Stock: public catalogue read.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_GetCards]
    @ProductIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Id], p.[ProductCode], p.[Slug], p.[Name], p.[ShortDescription], p.[CategoryId], c.[Name] AS [CategoryName],
           c.[Slug] AS [CategorySlug], p.[BrandId], b.[Name] AS [BrandName], p.[SellerId], s.[StoreName] AS [SellerName],
           s.[Slug] AS [SellerSlug], s.[IsOfficialStore], p.[MinPrice] AS [Price], p.[MinPriceMrp] AS [Mrp],
           p.[MaxDiscountPercent], p.[VariantCount], p.[DefaultVariantId], p.[PrimaryImageUrl], p.[ImageNote],
           p.[AvgRating], p.[RatingCount], p.[IsFeatured],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv
                                  JOIN [inventory].[Stock] st ON st.[VariantId] = pv.[Id]
                                  WHERE pv.[ProductId] = p.[Id] AND pv.[IsDeleted] = 0 AND pv.[IsActive] = 1 AND st.[Available] > 0)
                     THEN 1 ELSE 0 END AS BIT) AS [InStock],
           p.[ApprovedAt]
    FROM @ProductIds i
    JOIN [catalog].[Products] p ON p.[Id] = i.[Id]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId] AND c.[IsActive] = 1
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId] AND s.[Status] = 5
    LEFT JOIN [catalog].[Brands] b ON b.[Id] = p.[BrandId]
    WHERE p.[Status] = 3 AND p.[IsDeleted] = 0
    ORDER BY i.[Ordinal];
END
GO
