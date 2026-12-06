-- One order line of the buyer, with what a product review needs: the product, variant, seller and whether the parcel
-- was delivered. Returns nothing when the line is not the buyer's (@UserId).
-- CanReview = 1 when the seller order has been delivered and the line was not cancelled (verified purchase rule).
CREATE OR ALTER PROCEDURE [ordering].[usp_OrderItem_GetForReview]
    @OrderItemId BIGINT,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT oi.[Id] AS [OrderItemId], o.[Id] AS [OrderId], o.[OrderNumber], so.[Id] AS [SellerOrderId], so.[SubOrderNumber],
           so.[SellerId], oi.[ProductId], oi.[VariantId], oi.[ProductName], oi.[ProductSlug], oi.[VariantText], oi.[ImageUrl],
           oi.[Status], so.[DeliveredAt],
           CAST(CASE WHEN so.[DeliveredAt] IS NOT NULL AND oi.[Status] <> 8 THEN 1 ELSE 0 END AS BIT) AS [CanReview]
    FROM [ordering].[OrderItems] oi
    JOIN [ordering].[Orders] o ON o.[Id] = oi.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[Id] = @OrderItemId AND o.[UserId] = @UserId;
END
GO
