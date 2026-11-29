-- Public shop page of an approved seller, by slug. Returns nothing for any other status.
-- Reads people.Addresses / States for the pickup city (display only).
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_GetPublic]
    @Slug VARCHAR (120)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.[Id], s.[SellerCode], s.[StoreName], s.[Slug], s.[LogoUrl], s.[BannerUrl], s.[Description], s.[SupportEmail],
           s.[IsOfficialStore], s.[Rating], s.[ApprovedAt], a.[City], st.[Name] AS [StateName]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerAddresses] sa ON sa.[SellerId] = s.[Id] AND sa.[Type] = 2 AND sa.[IsDeleted] = 0
    LEFT JOIN [people].[Addresses] a ON a.[Id] = sa.[AddressId]
    LEFT JOIN [people].[States] st ON st.[Id] = a.[StateId]
    WHERE s.[Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND s.[Status] = 5;

    SELECT sc.[CategorySlug], sc.[CategoryId]
    FROM [sellers].[SellerCategories] sc
    JOIN [sellers].[Sellers] s ON s.[Id] = sc.[SellerId]
    WHERE s.[Slug] = LOWER(LTRIM(RTRIM(@Slug))) AND s.[Status] = 5;
END
GO
