-- One coupon with its scope, by @Id or by @Code. @OwnerSellerId restricts to that seller's coupons.
-- @UserId (checkout): also returns how many times this user has used the coupon (orders not cancelled).
-- Result 1: coupon (+ UserUsedCount). Results 2-4: scope category ids, product ids, seller ids.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_Get]
    @Id            INT          = NULL,
    @Code          VARCHAR (30) = NULL,
    @OwnerSellerId BIGINT       = NULL,
    @UserId        BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CouponId INT =
        (SELECT [Id] FROM [promotions].[Coupons]
         WHERE ((@Id IS NOT NULL AND [Id] = @Id) OR (@Id IS NULL AND [Code] = @Code))
           AND (@OwnerSellerId IS NULL OR [SellerId] = @OwnerSellerId));

    SELECT c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue], c.[StartsAt],
           c.[EndsAt], c.[TotalLimit], c.[PerUserLimit], c.[UsedCount], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName],
           c.[IsPublic], c.[IsActive], c.[CreatedAt], c.[UpdatedAt], c.[RowVer],
           CASE WHEN @UserId IS NULL THEN 0
                ELSE (SELECT COUNT(*) FROM [promotions].[CouponUsages] u WHERE u.[CouponId] = c.[Id] AND u.[UserId] = @UserId AND u.[IsReversed] = 0)
           END AS [UserUsedCount]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE c.[Id] = @CouponId;

    SELECT [CategoryId] FROM [promotions].[CouponCategories] WHERE [CouponId] = @CouponId;
    SELECT [ProductId] FROM [promotions].[CouponProducts] WHERE [CouponId] = @CouponId;
    SELECT [SellerId] FROM [promotions].[CouponSellers] WHERE [CouponId] = @CouponId;
END
GO
