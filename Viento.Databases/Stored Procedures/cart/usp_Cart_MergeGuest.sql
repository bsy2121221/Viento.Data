-- On sign-in: moves the guest cart's lines into the user's cart and deletes the guest cart.
-- Same variant in both: quantities are added (up to @MaxQtyPerLine); the line is in the cart if it is in the cart in
-- either. The user's coupon is kept; otherwise the guest's coupon is used. Lines beyond @MaxLines are saved for later.
-- Unknown guest tokens are ignored. Returns the number of lines merged.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_MergeGuest]
    @UserId        BIGINT,
    @GuestToken    UNIQUEIDENTIFIER,
    @MaxQtyPerLine INT = 10,
    @MaxLines      INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    DECLARE @GuestCartId BIGINT, @GuestCoupon VARCHAR (30);
    SELECT @GuestCartId = [Id], @GuestCoupon = [CouponCode] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK)
    WHERE [GuestToken] = @GuestToken;

    IF @GuestCartId IS NULL
    BEGIN
        COMMIT;
        SELECT 0 AS [MergedLines];
        RETURN;
    END

    DECLARE @CartId BIGINT;
    SELECT @CartId = [Id] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
    IF @CartId IS NULL
    BEGIN
        INSERT INTO [cart].[Carts] ([UserId], [CreatedAt], [UpdatedAt]) VALUES (@UserId, @Now, @Now);
        SET @CartId = SCOPE_IDENTITY();
    END

    DECLARE @Merged INT = (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @GuestCartId);

    -- Same variant in both carts.
    UPDATE u
    SET [Qty] = CASE WHEN (CASE WHEN u.[IsSavedForLater] = 1 THEN 0 ELSE u.[Qty] END) + (CASE WHEN g.[IsSavedForLater] = 1 THEN 0 ELSE g.[Qty] END) > @MaxQtyPerLine
                     THEN @MaxQtyPerLine
                     WHEN u.[IsSavedForLater] = 1 AND g.[IsSavedForLater] = 1 THEN u.[Qty]
                     ELSE (CASE WHEN u.[IsSavedForLater] = 1 THEN 0 ELSE u.[Qty] END) + (CASE WHEN g.[IsSavedForLater] = 1 THEN 0 ELSE g.[Qty] END) END,
        [IsSavedForLater] = CASE WHEN u.[IsSavedForLater] = 1 AND g.[IsSavedForLater] = 1 THEN 1 ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [cart].[CartItems] u
    JOIN [cart].[CartItems] g ON g.[CartId] = @GuestCartId AND g.[VariantId] = u.[VariantId]
    WHERE u.[CartId] = @CartId;

    -- Guest-only variants.
    INSERT INTO [cart].[CartItems] ([CartId], [VariantId], [Qty], [IsSavedForLater], [AddedAt], [UpdatedAt])
    SELECT @CartId, g.[VariantId], CASE WHEN g.[Qty] > @MaxQtyPerLine THEN @MaxQtyPerLine ELSE g.[Qty] END, g.[IsSavedForLater], g.[AddedAt], @Now
    FROM [cart].[CartItems] g
    WHERE g.[CartId] = @GuestCartId
      AND NOT EXISTS (SELECT 1 FROM [cart].[CartItems] u WHERE u.[CartId] = @CartId AND u.[VariantId] = g.[VariantId]);

    -- Keep the cart within the line limit: the oldest extra lines go to "Saved for later".
    ;WITH [Active] AS
    (
        SELECT [IsSavedForLater], ROW_NUMBER() OVER (ORDER BY [AddedAt] DESC, [Id] DESC) AS [Rn]
        FROM [cart].[CartItems]
        WHERE [CartId] = @CartId AND [IsSavedForLater] = 0
    )
    UPDATE [Active] SET [IsSavedForLater] = 1 WHERE [Rn] > @MaxLines;

    UPDATE [cart].[Carts]
    SET [CouponCode] = ISNULL([CouponCode], @GuestCoupon), [UpdatedAt] = @Now
    WHERE [Id] = @CartId;

    DELETE FROM [cart].[Carts] WHERE [Id] = @GuestCartId; -- lines cascade

    COMMIT;

    SELECT @Merged AS [MergedLines];
END
GO
