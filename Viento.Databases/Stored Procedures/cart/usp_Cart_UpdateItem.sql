-- Changes a cart line: a new quantity (@Qty) and/or moves it to or from "Saved for later" (@IsSavedForLater).
-- NULL leaves that value as it is. Throws 56404 if the variant is not in the cart.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_UpdateItem]
    @UserId          BIGINT           = NULL,
    @GuestToken      UNIQUEIDENTIFIER = NULL,
    @VariantId       BIGINT,
    @Qty             INT              = NULL,
    @IsSavedForLater BIT              = NULL,
    @MaxQtyPerLine   INT              = 10,
    @MaxLines        INT              = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Qty IS NOT NULL AND @Qty < 1
        THROW 56400, N'Cart.InvalidQuantity|Quantity must be at least 1.', 1;
    IF @Qty IS NOT NULL AND @Qty > @MaxQtyPerLine
    BEGIN
        DECLARE @LimitMessage NVARCHAR (200) = CONCAT(N'Cart.QuantityLimit|You can buy up to ', @MaxQtyPerLine, N' units of an item in one order.');
        THROW 56409, @LimitMessage, 1;
    END

    DECLARE @CartId BIGINT =
        CASE WHEN @UserId IS NOT NULL
             THEN (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId)
             ELSE (SELECT [Id] FROM [cart].[Carts] WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL)
        END;

    BEGIN TRAN;

    DECLARE @WasSaved BIT;
    SELECT @WasSaved = [IsSavedForLater] FROM [cart].[CartItems] WITH (UPDLOCK)
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    IF @WasSaved IS NULL
        THROW 56404, N'Cart.ItemNotFound|This item is not in your cart.', 1;

    IF @WasSaved = 1 AND @IsSavedForLater = 0
       AND (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @CartId AND [IsSavedForLater] = 0) >= @MaxLines
    BEGIN
        DECLARE @LinesMessage NVARCHAR (200) = CONCAT(N'Cart.TooManyItems|Your cart can hold up to ', @MaxLines, N' different items.');
        THROW 56409, @LinesMessage, 1;
    END

    UPDATE [cart].[CartItems]
    SET [Qty] = ISNULL(@Qty, [Qty]),
        [IsSavedForLater] = ISNULL(@IsSavedForLater, [IsSavedForLater]),
        [UpdatedAt] = @Now
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    UPDATE [cart].[Carts] SET [UpdatedAt] = @Now WHERE [Id] = @CartId;

    COMMIT;
END
GO
