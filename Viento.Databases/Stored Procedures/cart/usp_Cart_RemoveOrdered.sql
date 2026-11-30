-- After an order is placed: takes the ordered quantities out of the user's cart (lines that reach 0 are removed)
-- and removes the coupon. Lines added to the cart after checkout started are left alone.
CREATE OR ALTER PROCEDURE [cart].[usp_Cart_RemoveOrdered]
    @UserId BIGINT,
    @Items  [inventory].[StockQtyTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CartId BIGINT = (SELECT [Id] FROM [cart].[Carts] WHERE [UserId] = @UserId);
    IF @CartId IS NULL RETURN;

    BEGIN TRAN;

    DELETE c
    FROM [cart].[CartItems] c
    JOIN @Items i ON i.[VariantId] = c.[VariantId]
    WHERE c.[CartId] = @CartId AND c.[IsSavedForLater] = 0 AND c.[Qty] <= i.[Qty];

    UPDATE c
    SET [Qty] = c.[Qty] - i.[Qty], [UpdatedAt] = SYSUTCDATETIME()
    FROM [cart].[CartItems] c
    JOIN @Items i ON i.[VariantId] = c.[VariantId]
    WHERE c.[CartId] = @CartId AND c.[IsSavedForLater] = 0 AND c.[Qty] > i.[Qty];

    UPDATE [cart].[Carts] SET [CouponCode] = NULL, [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @CartId;

    COMMIT;
END
GO
