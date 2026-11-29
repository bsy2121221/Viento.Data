-- Approved sellers for the storefront (home page shops, seller directory): official store first, then newest.
-- Reads people.Addresses / States for the city and catalog.Products for the live product count (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_ListPublic]
    @Top INT = 24
AS
BEGIN
    SET NOCOUNT ON;

    SET @Top = CASE WHEN @Top < 1 THEN 24 WHEN @Top > 100 THEN 100 ELSE @Top END;

    SELECT TOP (@Top)
        s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[Description], s.[IsOfficialStore], s.[Rating],
        s.[ApprovedAt], a.[City], st.[Name] AS [StateName],
        (SELECT COUNT(*) FROM [catalog].[Products] p WHERE p.[SellerId] = s.[Id] AND p.[Status] = 3 AND p.[IsDeleted] = 0) AS [LiveProductCount],
        (SELECT STRING_AGG(sc.[CategorySlug], ',') FROM [sellers].[SellerCategories] sc WHERE sc.[SellerId] = s.[Id]) AS [CategorySlugs]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE s.[Status] = 5
    ORDER BY s.[IsOfficialStore] DESC, s.[ApprovedAt] DESC, s.[Id] DESC;
END
GO
