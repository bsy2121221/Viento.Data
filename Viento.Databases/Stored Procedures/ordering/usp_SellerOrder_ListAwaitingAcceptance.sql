-- Seller orders still waiting for the seller to accept them that were placed before @PlacedBefore (UTC). Used by the
-- seller SLA job, which cancels them and refunds the buyer.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_ListAwaitingAcceptance]
    @PlacedBefore DATETIME2 (3),
    @Top          INT = 50
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) so.[Id] AS [SellerOrderId], so.[OrderId], so.[SubOrderNumber], so.[SellerId], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    WHERE so.[Status] = 1 AND so.[CreatedAt] < @PlacedBefore
    ORDER BY so.[CreatedAt];
END
GO
