-- Removes a product from the customer's wishlist. Removing one that is not there does nothing.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_Remove]
    @UserId    BIGINT,
    @ProductId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE wi
    FROM [cart].[WishlistItems] wi
    JOIN [cart].[Wishlists] w ON w.[Id] = wi.[WishlistId]
    WHERE w.[UserId] = @UserId AND wi.[ProductId] = @ProductId;
END
GO
