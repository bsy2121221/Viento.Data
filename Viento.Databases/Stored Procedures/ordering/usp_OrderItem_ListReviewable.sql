-- The buyer's delivered order lines that can be reviewed (seller order delivered, line not cancelled), newest delivery
-- first. The API removes the lines already reviewed (reviews schema). @Top caps the list.
CREATE OR ALTER PROCEDURE [ordering].[usp_OrderItem_ListReviewable]
    @UserId BIGINT,
    @Top    INT = 100
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top)
           oi.[Id] AS [OrderItemId], o.[Id] AS [OrderId], o.[OrderNumber], so.[Id] AS [SellerOrderId], so.[SubOrderNumber],
           so.[SellerId], oi.[ProductId], oi.[VariantId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[ImageUrl],
           oi.[Status], so.[DeliveredAt], CAST(1 AS BIT) AS [CanReview]
    FROM [ordering].[Orders] o
    JOIN [ordering].[SellerOrders] so ON so.[OrderId] = o.[Id]
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = so.[Id]
    WHERE o.[UserId] = @UserId AND so.[DeliveredAt] IS NOT NULL AND oi.[Status] <> 8
    ORDER BY so.[DeliveredAt] DESC, oi.[Id];
END
GO
