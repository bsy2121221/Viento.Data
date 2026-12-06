-- A seller order of the buyer (@UserId), for rating the seller. Returns nothing when it is not the buyer's.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_GetForRating]
    @SubOrderNumber VARCHAR (20),
    @UserId         BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT so.[Id] AS [SellerOrderId], so.[SubOrderNumber], so.[SellerId], s.[StoreName], so.[DeliveredAt], so.[Status]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    WHERE so.[SubOrderNumber] = @SubOrderNumber AND o.[UserId] = @UserId;
END
GO
