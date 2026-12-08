-- Returns and exchanges requested in [@From, @To) (UTC); @SellerId: one seller.
-- Result sets: 1) totals (requests, returns, exchanges, rejected, refund value, units returned, units delivered in the
-- same period and the return rate), 2) by reason, 3) by top-level category, 4) by seller (top 20).
-- Rejected (3) and buyer-cancelled (8) requests are counted separately and left out of the units and value.
CREATE OR ALTER PROCEDURE [reporting].[usp_Returns_Report]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @R TABLE ([Id] BIGINT PRIMARY KEY, [SellerId] BIGINT, [Type] TINYINT, [Status] TINYINT, [ReasonCode] VARCHAR (30),
                      [RefundAmount] DECIMAL (12, 2), [Active] BIT);
    INSERT INTO @R
    SELECT r.[Id], r.[SellerId], r.[Type], r.[Status], r.[ReasonCode], r.[RefundAmount],
           CASE WHEN r.[Status] IN (3, 8) THEN 0 ELSE 1 END
    FROM [ordering].[ReturnRequests] r
    WHERE r.[RequestedAt] >= @From AND r.[RequestedAt] < @To
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId);

    DECLARE @Delivered INT = ISNULL((SELECT SUM(oi.[Qty])
                                     FROM [ordering].[SellerOrders] so
                                     JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = so.[Id]
                                     WHERE so.[DeliveredAt] >= @From AND so.[DeliveredAt] < @To
                                       AND (@SellerId IS NULL OR so.[SellerId] = @SellerId)
                                       AND oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @Units INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri JOIN @R r ON r.[Id] = ri.[ReturnRequestId]
                                 WHERE r.[Active] = 1), 0);

    SELECT COUNT(*) AS [Requests],
           SUM(CASE WHEN [Type] = 1 AND [Active] = 1 THEN 1 ELSE 0 END) AS [Returns],
           SUM(CASE WHEN [Type] = 2 AND [Active] = 1 THEN 1 ELSE 0 END) AS [Exchanges],
           SUM(CASE WHEN [Status] = 3 THEN 1 ELSE 0 END) AS [Rejected],
           SUM(CASE WHEN [Status] = 8 THEN 1 ELSE 0 END) AS [CancelledByBuyer],
           SUM(CASE WHEN [Status] IN (1, 2, 4, 5, 6, 9) THEN 1 ELSE 0 END) AS [Open],
           ISNULL(SUM(CASE WHEN [Type] = 1 AND [Active] = 1 THEN [RefundAmount] END), 0) AS [RefundValue],
           @Units AS [UnitsReturned], @Delivered AS [UnitsDelivered],
           CASE WHEN @Delivered = 0 THEN 0 ELSE CAST(100.0 * @Units / @Delivered AS DECIMAL (6, 2)) END AS [ReturnRatePercent]
    FROM @R;

    SELECT r.[ReasonCode], COUNT(*) AS [Requests], SUM(CASE WHEN r.[Type] = 2 THEN 1 ELSE 0 END) AS [Exchanges],
           ISNULL(SUM(ri.[Qty]), 0) AS [Units], ISNULL(SUM(CASE WHEN r.[Type] = 1 THEN r.[RefundAmount] END), 0) AS [RefundValue]
    FROM @R r
    OUTER APPLY (SELECT SUM(x.[Qty]) AS [Qty] FROM [ordering].[ReturnItems] x WHERE x.[ReturnRequestId] = r.[Id]) ri
    WHERE r.[Active] = 1
    GROUP BY r.[ReasonCode]
    ORDER BY COUNT(*) DESC, r.[ReasonCode];

    SELECT ISNULL(top1.[Id], c.[Id]) AS [CategoryId], ISNULL(top1.[Name], c.[Name]) AS [CategoryName],
           COUNT(DISTINCT r.[Id]) AS [Requests], SUM(ri.[Qty]) AS [Units], SUM(ri.[RefundAmount]) AS [RefundValue]
    FROM @R r
    JOIN [ordering].[ReturnItems] ri ON ri.[ReturnRequestId] = r.[Id]
    JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
    JOIN [catalog].[Products] p ON p.[Id] = oi.[ProductId]
    JOIN [catalog].[Categories] c ON c.[Id] = p.[CategoryId]
    LEFT JOIN [catalog].[Categories] par ON par.[Id] = c.[ParentId]
    LEFT JOIN [catalog].[Categories] top1 ON top1.[Id] = ISNULL(par.[ParentId], c.[ParentId])
    WHERE r.[Active] = 1
    GROUP BY ISNULL(top1.[Id], c.[Id]), ISNULL(top1.[Name], c.[Name])
    ORDER BY SUM(ri.[Qty]) DESC;

    SELECT TOP (20) r.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], COUNT(*) AS [Requests],
           SUM(CASE WHEN r.[Active] = 1 THEN 1 ELSE 0 END) AS [Accepted],
           ISNULL(SUM(CASE WHEN r.[Type] = 1 AND r.[Active] = 1 THEN r.[RefundAmount] END), 0) AS [RefundValue]
    FROM @R r
    JOIN [sellers].[Sellers] s ON s.[Id] = r.[SellerId]
    GROUP BY r.[SellerId], s.[SellerCode], s.[StoreName]
    ORDER BY COUNT(*) DESC, r.[SellerId];
END
GO
