-- Stores a seller's average rating from buyers (reviews.SellerRatings, averaged by reviews.usp_SellerRating_Save).
-- NULL clears it (no ratings yet). Called by the API in the same unit of work as the rating.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_SetRating]
    @SellerId BIGINT,
    @Rating   DECIMAL (3, 2) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [sellers].[Sellers] SET [Rating] = @Rating WHERE [Id] = @SellerId;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;
END
GO
