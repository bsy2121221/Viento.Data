-- Adds a quantity of a variant to the cart, creating the cart if needed.
-- Signed in: @UserId. Guest: @UserId NULL and @GuestToken (a new guest cart is created, with a new token, when the
-- token is missing or unknown). Returns the cart's GuestToken (NULL for a user cart).
-- A line that was saved for later is moved back to the cart. The caller has already checked that the variant can be
-- bought and that the new quantity is in stock; this procedure enforces the per-line and per-cart limits.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_AddItem]
    @UserId        BIGINT           = NULL,
    @GuestToken    UNIQUEIDENTIFIER = NULL,
    @VariantId     BIGINT,
    @Qty           INT,
    @MaxQtyPerLine INT              = 10,
    @MaxLines      INT              = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Qty < 1
        THROW 56400, N'Cart.InvalidQuantity|Quantity must be at least 1.', 1;

    BEGIN TRAN;

    DECLARE @CartId BIGINT, @Token UNIQUEIDENTIFIER;

    IF @UserId IS NOT NULL
    BEGIN
        SELECT @CartId = [Id] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
        IF @CartId IS NULL
        BEGIN
            INSERT INTO [cart].[Carts] ([UserId], [CreatedAt], [UpdatedAt]) VALUES (@UserId, @Now, @Now);
            SET @CartId = SCOPE_IDENTITY();
        END
    END
    ELSE
    BEGIN
        SELECT @CartId = [Id], @Token = [GuestToken] FROM [cart].[Carts] WITH (UPDLOCK, HOLDLOCK)
        WHERE [GuestToken] = @GuestToken AND @GuestToken IS NOT NULL;
        IF @CartId IS NULL
        BEGIN
            SET @Token = NEWID();
            INSERT INTO [cart].[Carts] ([GuestToken], [CreatedAt], [UpdatedAt]) VALUES (@Token, @Now, @Now);
            SET @CartId = SCOPE_IDENTITY();
        END
    END

    DECLARE @Existing INT, @WasSaved BIT;
    SELECT @Existing = [Qty], @WasSaved = [IsSavedForLater] FROM [cart].[CartItems] WITH (UPDLOCK)
    WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    -- A saved-for-later line starts again from the added quantity.
    DECLARE @NewQty INT = CASE WHEN @Existing IS NULL OR @WasSaved = 1 THEN @Qty ELSE @Existing + @Qty END;
    IF @NewQty > @MaxQtyPerLine
    BEGIN
        DECLARE @LimitMessage NVARCHAR (200) = CONCAT(N'Cart.QuantityLimit|You can buy up to ', @MaxQtyPerLine, N' units of an item in one order.');
        THROW 56409, @LimitMessage, 1;
    END

    IF @Existing IS NULL
    BEGIN
        IF (SELECT COUNT(*) FROM [cart].[CartItems] WHERE [CartId] = @CartId AND [IsSavedForLater] = 0) >= @MaxLines
        BEGIN
            DECLARE @LinesMessage NVARCHAR (200) = CONCAT(N'Cart.TooManyItems|Your cart can hold up to ', @MaxLines, N' different items.');
            THROW 56409, @LinesMessage, 1;
        END

        INSERT INTO [cart].[CartItems] ([CartId], [VariantId], [Qty], [IsSavedForLater], [AddedAt], [UpdatedAt])
        VALUES (@CartId, @VariantId, @NewQty, 0, @Now, @Now);
    END
    ELSE
        UPDATE [cart].[CartItems]
        SET [Qty] = @NewQty, [IsSavedForLater] = 0, [UpdatedAt] = @Now,
            [AddedAt] = CASE WHEN @WasSaved = 1 THEN @Now ELSE [AddedAt] END
        WHERE [CartId] = @CartId AND [VariantId] = @VariantId;

    UPDATE [cart].[Carts] SET [UpdatedAt] = @Now WHERE [Id] = @CartId;

    COMMIT;

    SELECT @Token AS [GuestToken], @NewQty AS [Qty];
END
GO
