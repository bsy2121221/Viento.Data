-- Creates (@Id NULL) or updates a commission rule. Two active rules for the same scope, seller and category may not
-- overlap in time (62409). Updating needs the RowVer that was read (62409 when someone else changed it).
-- Changing a rule never changes seller orders already posted: their commission is stored in finance.SellerOrderPostings.
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_Save]
    @Id            INT             = NULL,
    @Scope         TINYINT,
    @CategoryId    INT             = NULL,
    @SellerId      BIGINT          = NULL,
    @Percent       DECIMAL (5, 2),
    @FixedFee      DECIMAL (12, 2) = 0,
    @EffectiveFrom DATETIME2 (3),
    @EffectiveTo   DATETIME2 (3)   = NULL,
    @IsActive      BIT             = 1,
    @Note          NVARCHAR (300)  = NULL,
    @ByUserId      BIGINT,
    @RowVer        BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Scope NOT IN (1, 2, 3)
        THROW 62400, N'Finance.InvalidScope|Choose default, category or seller.', 1;
    IF (@Scope = 1 AND (@CategoryId IS NOT NULL OR @SellerId IS NOT NULL))
       OR (@Scope = 2 AND (@CategoryId IS NULL OR @SellerId IS NOT NULL))
       OR (@Scope = 3 AND @SellerId IS NULL)
        THROW 62400, N'Finance.InvalidScope|A category rule needs a category; a seller rule needs a seller.', 1;
    IF @Percent NOT BETWEEN 0 AND 50 OR ISNULL(@FixedFee, 0) NOT BETWEEN 0 AND 10000
        THROW 62400, N'Finance.InvalidCommission|Commission must be 0-50% with a fixed fee of 0-10,000.', 1;
    IF @EffectiveTo IS NOT NULL AND @EffectiveTo <= @EffectiveFrom
        THROW 62400, N'Finance.InvalidDates|The end date must be after the start date.', 1;
    IF @CategoryId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 62404, N'Finance.CategoryNotFound|Category not found.', 1;
    IF @SellerId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Id] = @SellerId)
        THROW 62404, N'Finance.SellerNotFound|Seller not found.', 1;

    BEGIN TRAN;

    IF @IsActive = 1 AND EXISTS (
        SELECT 1 FROM [finance].[CommissionRules] r WITH (UPDLOCK, HOLDLOCK)
        WHERE r.[IsActive] = 1 AND (@Id IS NULL OR r.[Id] <> @Id)
          AND r.[Scope] = @Scope
          AND ISNULL(r.[SellerId], 0) = ISNULL(@SellerId, 0)
          AND ISNULL(r.[CategoryId], 0) = ISNULL(@CategoryId, 0)
          AND r.[EffectiveFrom] < ISNULL(@EffectiveTo, '9999-12-31')
          AND ISNULL(r.[EffectiveTo], '9999-12-31') > @EffectiveFrom)
        THROW 62409, N'Finance.RuleOverlaps|Another active rule for the same seller/category covers these dates. End it first.', 1;

    IF @Id IS NULL
    BEGIN
        INSERT INTO [finance].[CommissionRules] ([Scope], [CategoryId], [SellerId], [Percent], [FixedFee], [EffectiveFrom],
                                                 [EffectiveTo], [IsActive], [Note], [CreatedBy])
        VALUES (@Scope, @CategoryId, @SellerId, @Percent, ISNULL(@FixedFee, 0), @EffectiveFrom, @EffectiveTo, @IsActive, @Note, @ByUserId);
        SET @Id = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        UPDATE [finance].[CommissionRules]
        SET [Scope] = @Scope, [CategoryId] = @CategoryId, [SellerId] = @SellerId, [Percent] = @Percent,
            [FixedFee] = ISNULL(@FixedFee, 0), [EffectiveFrom] = @EffectiveFrom, [EffectiveTo] = @EffectiveTo,
            [IsActive] = @IsActive, [Note] = @Note, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
        WHERE [Id] = @Id AND (@RowVer IS NULL OR [RowVer] = @RowVer);

        IF @@ROWCOUNT = 0
        BEGIN
            IF EXISTS (SELECT 1 FROM [finance].[CommissionRules] WHERE [Id] = @Id)
                THROW 62409, N'Finance.Concurrency|This rule was changed by someone else. Reload and try again.', 1;
            THROW 62404, N'Finance.RuleNotFound|Commission rule not found.', 1;
        END
    END

    COMMIT;

    SELECT @Id AS [Id];
END
GO
