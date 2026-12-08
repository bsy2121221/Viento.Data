-- Delivered seller orders ready for the seller ledger (finance job): money not posted yet (NetPayable IS NULL), the
-- return window closed (DeliveredAt + the longest ReturnPolicyDays of its active lines, + @GraceHours) and no return or
-- exchange still open. @SellerOrderId: only that one (admin "post now"; the window and open-return checks still apply).
-- Result sets: 1) seller orders, 2) their lines, 3) refunded return quantities per line (returns with Status Refunded).
-- Reads catalog.Products (category for the commission rule) and shipping.Shipments (self-shipped or not); finance read,
-- see README.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_ListForPosting]
    @Now           DATETIME2 (3) = NULL,
    @GraceHours    INT           = 24,
    @Top           INT           = 200,
    @SellerOrderId BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    DECLARE @Ready TABLE ([Id] BIGINT PRIMARY KEY, [ReturnWindowEndAt] DATETIME2 (3) NOT NULL);

    INSERT INTO @Ready ([Id], [ReturnWindowEndAt])
    SELECT TOP (@Top) so.[Id], DATEADD(DAY, w.[Days], so.[DeliveredAt])
    FROM [ordering].[SellerOrders] so
    CROSS APPLY (SELECT ISNULL(MAX(CAST(oi.[ReturnPolicyDays] AS INT)), 0) AS [Days]
                 FROM [ordering].[OrderItems] oi
                 WHERE oi.[SellerOrderId] = so.[Id] AND oi.[Status] <> 8) w
    WHERE so.[Status] = 7
      AND so.[NetPayable] IS NULL
      AND so.[DeliveredAt] IS NOT NULL
      AND (@SellerOrderId IS NULL OR so.[Id] = @SellerOrderId)
      AND DATEADD(HOUR, @GraceHours, DATEADD(DAY, w.[Days], so.[DeliveredAt])) <= @Now
      AND NOT EXISTS (SELECT 1 FROM [ordering].[ReturnRequests] r
                      WHERE r.[SellerOrderId] = so.[Id] AND r.[Status] IN (1, 2, 4, 5, 6, 9))
    ORDER BY so.[DeliveredAt], so.[Id];

    SELECT so.[Id], so.[SellerId], so.[OrderId], o.[OrderNumber], so.[SubOrderNumber], o.[PlacedAt], o.[PaymentMethod],
           so.[DeliveredAt], r.[ReturnWindowEndAt], so.[ItemsTotal], so.[DiscountTotal], so.[PlatformDiscount], so.[SellerDiscount],
           so.[ShippingFee], so.[Total],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [shipping].[Shipments] sh
                                  WHERE sh.[SellerOrderId] = so.[Id] AND sh.[Direction] = 1 AND sh.[Mode] = 2 AND sh.[Status] = 5)
                     THEN 1 ELSE 0 END AS BIT) AS [IsSelfShipped]
    FROM @Ready r
    JOIN [ordering].[SellerOrders] so ON so.[Id] = r.[Id]
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    ORDER BY so.[DeliveredAt], so.[Id];

    SELECT oi.[Id], oi.[SellerOrderId], oi.[ProductId], p.[CategoryId], oi.[ProductName], oi.[VariantText], oi.[Sku], oi.[GstRate],
           oi.[UnitPrice], oi.[Qty], oi.[Discount], oi.[TaxAmount], oi.[LineTotal], oi.[Status], oi.[ReturnedQty]
    FROM @Ready r
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = r.[Id]
    LEFT JOIN [catalog].[Products] p ON p.[Id] = oi.[ProductId]
    ORDER BY oi.[SellerOrderId], oi.[Id];

    SELECT ri.[OrderItemId], SUM(ri.[Qty]) AS [Qty], SUM(ri.[RefundAmount]) AS [RefundAmount]
    FROM @Ready r
    JOIN [ordering].[ReturnRequests] rr ON rr.[SellerOrderId] = r.[Id] AND rr.[Type] = 1 AND rr.[Status] = 7
    JOIN [ordering].[ReturnItems] ri ON ri.[ReturnRequestId] = rr.[Id]
    GROUP BY ri.[OrderItemId];
END
GO
