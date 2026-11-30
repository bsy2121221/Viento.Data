-- Records that an order used a coupon and counts it against the limits (coupon row locked, so parallel orders
-- cannot exceed TotalLimit or PerUserLimit). Recording the same order twice does nothing.
-- @EnforceLimits = 1 (COD: the order can still be refused) throws 60409 when a limit is reached.
-- @EnforceLimits = 0 (online payment already captured) records the use anyway, so a paid order is never refused.
CREATE OR ALTER PROCEDURE [promotions].[usp_CouponUsage_Record]
    @CouponId       INT,
    @UserId         BIGINT,
    @OrderId        BIGINT,
    @DiscountAmount DECIMAL (12, 2),
    @EnforceLimits  BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @TotalLimit INT, @PerUserLimit INT, @UsedCount INT, @Found BIT = 0;
    SELECT @TotalLimit = [TotalLimit], @PerUserLimit = [PerUserLimit], @UsedCount = [UsedCount], @Found = 1
    FROM [promotions].[Coupons] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @CouponId;

    IF @Found = 0
        THROW 60404, N'Promotions.CouponNotFound|Coupon not found.', 1;

    IF EXISTS (SELECT 1 FROM [promotions].[CouponUsages] WHERE [CouponId] = @CouponId AND [OrderId] = @OrderId)
    BEGIN
        COMMIT;
        RETURN;
    END

    IF @EnforceLimits = 1
    BEGIN
        IF @TotalLimit IS NOT NULL AND @UsedCount >= @TotalLimit
            THROW 60409, N'Promotions.CouponExhausted|This coupon has been fully redeemed. Remove it to continue.', 1;
        IF @PerUserLimit IS NOT NULL
           AND (SELECT COUNT(*) FROM [promotions].[CouponUsages] WHERE [CouponId] = @CouponId AND [UserId] = @UserId AND [IsReversed] = 0) >= @PerUserLimit
            THROW 60409, N'Promotions.CouponUsedUp|You have already used this coupon the maximum number of times. Remove it to continue.', 1;
    END

    INSERT INTO [promotions].[CouponUsages] ([CouponId], [UserId], [OrderId], [DiscountAmount]) VALUES (@CouponId, @UserId, @OrderId, @DiscountAmount);
    UPDATE [promotions].[Coupons] SET [UsedCount] = [UsedCount] + 1 WHERE [Id] = @CouponId;

    COMMIT;
END
GO
