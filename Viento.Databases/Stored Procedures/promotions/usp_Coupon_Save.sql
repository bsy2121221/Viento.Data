-- Creates (@Id NULL) or updates a coupon and replaces its scope lists. Returns the coupon id.
-- Admin: @OwnerSellerId NULL; FundedBy/SellerId as given. Seller: @OwnerSellerId = the signed-in seller; the coupon is
-- always seller-funded for that seller, and another seller's coupon is reported as not found.
-- The code cannot change once the coupon has been used. Updates check @RowVer.
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_Save]
    @Id            INT              = NULL,
    @Code          VARCHAR (30),
    @Title         NVARCHAR (100),
    @Description   NVARCHAR (300)   = NULL,
    @Type          TINYINT,
    @Value         DECIMAL (12, 2),
    @MaxDiscount   DECIMAL (12, 2)  = NULL,
    @MinOrderValue DECIMAL (12, 2)  = 0,
    @StartsAt      DATETIME2 (3),
    @EndsAt        DATETIME2 (3)    = NULL,
    @TotalLimit    INT              = NULL,
    @PerUserLimit  INT              = NULL,
    @FundedBy      TINYINT          = 1,
    @SellerId      BIGINT           = NULL,
    @IsPublic      BIT              = 1,
    @IsActive      BIT              = 1,
    @CategoryIds   [catalog].[IdListTvp] READONLY,
    @ProductIds    [catalog].[IdListTvp] READONLY,
    @SellerIds     [catalog].[IdListTvp] READONLY,
    @OwnerSellerId BIGINT           = NULL,
    @RowVer        BINARY (8)       = NULL,
    @UserId        BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @OwnerSellerId IS NOT NULL
        SELECT @FundedBy = 2, @SellerId = @OwnerSellerId;
    IF @FundedBy = 1
        SET @SellerId = NULL;
    IF @Type = 3
        SELECT @Value = 0, @MaxDiscount = NULL;
    IF @Type = 1
        SET @MaxDiscount = NULL;

    IF @FundedBy = 2 AND @SellerId IS NULL
        THROW 60400, N'Promotions.SellerRequired|Choose the seller who funds this coupon.', 1;
    IF @FundedBy = 2 AND EXISTS (SELECT 1 FROM @SellerIds WHERE [Id] <> @SellerId)
        THROW 60400, N'Promotions.InvalidSellerScope|A seller coupon applies only to that seller''s products.', 1;
    IF @EndsAt IS NOT NULL AND @EndsAt <= @StartsAt
        THROW 60400, N'Promotions.InvalidDates|The end date must be after the start date.', 1;
    IF EXISTS (SELECT 1 FROM [promotions].[Coupons] WHERE [Code] = @Code AND (@Id IS NULL OR [Id] <> @Id))
        THROW 60409, N'Promotions.DuplicateCode|Another coupon already uses this code.', 1;

    BEGIN TRAN;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [promotions].[Coupons]
            ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [StartsAt], [EndsAt], [TotalLimit],
             [PerUserLimit], [FundedBy], [SellerId], [IsPublic], [IsActive], [CreatedAt], [CreatedBy])
        VALUES
            (@Code, @Title, @Description, @Type, @Value, @MaxDiscount, @MinOrderValue, @StartsAt, @EndsAt, @TotalLimit,
             @PerUserLimit, @FundedBy, @SellerId, @IsPublic, @IsActive, @Now, @UserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentCode VARCHAR (30), @CurrentRowVer BINARY (8), @UsedCount INT, @CurrentSeller BIGINT;
        SELECT @CurrentCode = [Code], @CurrentRowVer = [RowVer], @UsedCount = [UsedCount], @CurrentSeller = [SellerId]
        FROM [promotions].[Coupons] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @Id;

        IF @CurrentCode IS NULL OR (@OwnerSellerId IS NOT NULL AND ISNULL(@CurrentSeller, 0) <> @OwnerSellerId)
            THROW 60404, N'Promotions.CouponNotFound|Coupon not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 60409, N'Promotions.Concurrency|This coupon was changed by someone else. Reload and try again.', 1;
        IF @UsedCount > 0 AND @CurrentCode <> @Code
            THROW 60409, N'Promotions.CodeLocked|The code of a coupon that has been used cannot be changed.', 1;
        IF @TotalLimit IS NOT NULL AND @TotalLimit < @UsedCount
            THROW 60400, N'Promotions.LimitBelowUsage|The total limit cannot be lower than the number of times the coupon was already used.', 1;

        UPDATE [promotions].[Coupons]
        SET [Code] = @Code, [Title] = @Title, [Description] = @Description, [Type] = @Type, [Value] = @Value,
            [MaxDiscount] = @MaxDiscount, [MinOrderValue] = @MinOrderValue, [StartsAt] = @StartsAt, [EndsAt] = @EndsAt,
            [TotalLimit] = @TotalLimit, [PerUserLimit] = @PerUserLimit, [FundedBy] = @FundedBy, [SellerId] = @SellerId,
            [IsPublic] = @IsPublic, [IsActive] = @IsActive, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @Id;

        DELETE FROM [promotions].[CouponCategories] WHERE [CouponId] = @Id;
        DELETE FROM [promotions].[CouponProducts] WHERE [CouponId] = @Id;
        DELETE FROM [promotions].[CouponSellers] WHERE [CouponId] = @Id;
    END

    INSERT INTO [promotions].[CouponCategories] ([CouponId], [CategoryId]) SELECT @Id, [Id] FROM @CategoryIds;
    INSERT INTO [promotions].[CouponProducts] ([CouponId], [ProductId]) SELECT @Id, [Id] FROM @ProductIds;
    INSERT INTO [promotions].[CouponSellers] ([CouponId], [SellerId]) SELECT @Id, [Id] FROM @SellerIds;

    COMMIT;

    SELECT @Id AS [Id];
END
GO
