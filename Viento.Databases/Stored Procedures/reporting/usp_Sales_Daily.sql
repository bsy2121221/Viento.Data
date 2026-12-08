-- Sales by local day (@UtcOffsetMinutes) for orders placed in [@From, @To) (UTC).
-- @SellerId NULL: the whole marketplace from ordering.Orders (GMV = grand total incl. delivery and COD fees).
-- @SellerId set: that seller's parcels from ordering.SellerOrders (no COD fee; the seller's share of the order).
-- Cancelled = value of lines cancelled; Returned = refund value of returns (not rejected/cancelled) on those orders.
CREATE OR ALTER PROCEDURE [reporting].[usp_Sales_Daily]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @SellerId         BIGINT = NULL,
    @UtcOffsetMinutes INT    = 330
AS
BEGIN
    SET NOCOUNT ON;

    IF @SellerId IS NULL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE) AS [Day],
               COUNT(*) AS [Orders], SUM(o.[ItemCount]) AS [Units], SUM(o.[ItemsTotal]) AS [ItemsValue],
               SUM(o.[DiscountTotal]) AS [Discount], SUM(o.[ShippingTotal]) AS [Shipping], SUM(o.[CodFee]) AS [CodFee],
               SUM(o.[GrandTotal]) AS [Gmv], SUM(o.[TaxTotal]) AS [Tax],
               SUM(ISNULL(c.[Amount], 0)) AS [Cancelled], SUM(ISNULL(r.[Amount], 0)) AS [Returned],
               SUM(o.[GrandTotal]) - SUM(ISNULL(c.[Amount], 0)) - SUM(ISNULL(r.[Amount], 0)) AS [NetSales],
               SUM(CASE WHEN o.[PaymentMethod] = 1 THEN 1 ELSE 0 END) AS [CodOrders]
        FROM [ordering].[Orders] o
        OUTER APPLY (SELECT SUM(x.[Amount]) AS [Amount] FROM [ordering].[Cancellations] x WHERE x.[OrderId] = o.[Id]) c
        OUTER APPLY (SELECT SUM(x.[RefundAmount]) AS [Amount] FROM [ordering].[ReturnRequests] x
                     WHERE x.[OrderId] = o.[Id] AND x.[Type] = 1 AND x.[Status] NOT IN (3, 8)) r
        WHERE o.[PlacedAt] >= @From AND o.[PlacedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE)
        ORDER BY [Day];
    ELSE
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, so.[CreatedAt]) AS DATE) AS [Day],
               COUNT(*) AS [Orders], SUM(so.[ItemCount]) AS [Units], SUM(so.[ItemsTotal]) AS [ItemsValue],
               SUM(so.[DiscountTotal]) AS [Discount], SUM(so.[ShippingFee]) AS [Shipping], CAST(0 AS DECIMAL (12, 2)) AS [CodFee],
               SUM(so.[Total]) AS [Gmv], SUM(so.[TaxTotal]) AS [Tax],
               SUM(ISNULL(c.[Amount], 0)) AS [Cancelled], SUM(ISNULL(r.[Amount], 0)) AS [Returned],
               SUM(so.[Total]) - SUM(ISNULL(c.[Amount], 0)) - SUM(ISNULL(r.[Amount], 0)) AS [NetSales],
               SUM(CASE WHEN o.[PaymentMethod] = 1 THEN 1 ELSE 0 END) AS [CodOrders]
        FROM [ordering].[SellerOrders] so
        JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
        OUTER APPLY (SELECT SUM(x.[Amount]) AS [Amount] FROM [ordering].[Cancellations] x WHERE x.[SellerOrderId] = so.[Id]) c
        OUTER APPLY (SELECT SUM(x.[RefundAmount]) AS [Amount] FROM [ordering].[ReturnRequests] x
                     WHERE x.[SellerOrderId] = so.[Id] AND x.[Type] = 1 AND x.[Status] NOT IN (3, 8)) r
        WHERE so.[SellerId] = @SellerId AND so.[CreatedAt] >= @From AND so.[CreatedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, so.[CreatedAt]) AS DATE)
        ORDER BY [Day];
END
GO
