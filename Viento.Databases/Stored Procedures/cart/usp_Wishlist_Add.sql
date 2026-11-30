-- Adds a product to the customer's wishlist (creates the wishlist if needed). Adding it again does nothing.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_Add]
    @UserId    BIGINT,
    @ProductId BIGINT,
    @MaxItems  INT = 200
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @WishlistId BIGINT;
    SELECT @WishlistId = [Id] FROM [cart].[Wishlists] WITH (UPDLOCK, HOLDLOCK) WHERE [UserId] = @UserId;
    IF @WishlistId IS NULL
    BEGIN
        INSERT INTO [cart].[Wishlists] ([UserId]) VALUES (@UserId);
        SET @WishlistId = SCOPE_IDENTITY();
    END

    IF NOT EXISTS (SELECT 1 FROM [cart].[WishlistItems] WHERE [WishlistId] = @WishlistId AND [ProductId] = @ProductId)
    BEGIN
        IF (SELECT COUNT(*) FROM [cart].[WishlistItems] WHERE [WishlistId] = @WishlistId) >= @MaxItems
        BEGIN
            DECLARE @Message NVARCHAR (200) = CONCAT(N'Cart.WishlistFull|Your wishlist can hold up to ', @MaxItems, N' products. Remove some to add more.');
            THROW 56409, @Message, 1;
        END

        INSERT INTO [cart].[WishlistItems] ([WishlistId], [ProductId]) VALUES (@WishlistId, @ProductId);
    END

    COMMIT;
END
GO
