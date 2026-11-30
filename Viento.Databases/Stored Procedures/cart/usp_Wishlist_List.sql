-- The products on a customer's wishlist, newest first. The service loads the product cards from the catalogue.
CREATE OR ALTER PROCEDURE [cart].[usp_Wishlist_List]
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT wi.[ProductId], wi.[AddedAt]
    FROM [cart].[Wishlists] w
    JOIN [cart].[WishlistItems] wi ON wi.[WishlistId] = w.[Id]
    WHERE w.[UserId] = @UserId
    ORDER BY wi.[AddedAt] DESC;
END
GO
