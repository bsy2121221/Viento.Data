-- Coupons shown to shoppers under "Available offers": public, active, running now and not used up.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_ListPublic]
    @Top INT = 20
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    SELECT TOP (@Top) c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue],
           c.[StartsAt], c.[EndsAt], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE c.[IsActive] = 1 AND c.[IsPublic] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
      AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit])
      AND (c.[SellerId] IS NULL OR s.[Status] = 5)
    ORDER BY c.[FundedBy], c.[MinOrderValue], c.[Id] DESC;
END
GO
