-- The buyer's seller ratings for the given seller orders (to show them in the to-review list).
CREATE OR ALTER PROCEDURE [reviews].[usp_SellerRating_ListBySellerOrders]
    @UserId         BIGINT,
    @SellerOrderIds [catalog].[IdListTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;

    SELECT sr.[SellerOrderId], sr.[Rating], sr.[Comment], ISNULL(sr.[UpdatedAt], sr.[CreatedAt]) AS [RatedAt]
    FROM @SellerOrderIds i
    JOIN [reviews].[SellerRatings] sr ON sr.[SellerOrderId] = i.[Id]
    WHERE sr.[UserId] = @UserId;
END
GO
