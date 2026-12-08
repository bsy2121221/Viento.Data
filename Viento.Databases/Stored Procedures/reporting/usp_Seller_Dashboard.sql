-- Seller dashboard for the seller's parcels created in [@From, @To) (UTC), days in local time (@UtcOffsetMinutes).
-- Result sets: 1) KPIs for the period, 2) per day: orders, units, sales, 3) work waiting now (orders to accept, to pack,
-- to ship, in transit, returns to handle, questions to answer, reviews), 4) top 5 products by sales.
-- Sales = value of the seller's lines (after discounts, before delivery fees), cancelled lines excluded.
-- Reporting procedure: reads ordering, reviews and sellers (read only). The payout summary comes from
-- finance.usp_Ledger_Balance and low stock from inventory (separate calls).
CREATE OR ALTER PROCEDURE [reporting].[usp_Seller_Dashboard]
    @SellerId         BIGINT,
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @S TABLE ([Id] BIGINT PRIMARY KEY, [Status] TINYINT, [CreatedAt] DATETIME2 (3));
    INSERT INTO @S
    SELECT so.[Id], so.[Status], so.[CreatedAt]
    FROM [ordering].[SellerOrders] so
    WHERE so.[SellerId] = @SellerId AND so.[CreatedAt] >= @From AND so.[CreatedAt] < @To;

    DECLARE @Orders INT = (SELECT COUNT(*) FROM @S);
    DECLARE @Sales DECIMAL (14, 2) = ISNULL((SELECT SUM(oi.[LineTotal]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
                                             WHERE oi.[Status] <> 8), 0);
    DECLARE @Delivered INT = ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
                                     WHERE oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @Returned INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri
                                    JOIN [ordering].[ReturnRequests] r ON r.[Id] = ri.[ReturnRequestId]
                                    JOIN @S s ON s.[Id] = r.[SellerOrderId]
                                    WHERE r.[Status] NOT IN (3, 8)), 0);

    SELECT @Orders AS [Orders],
           ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId] WHERE oi.[Status] <> 8), 0) AS [Units],
           @Sales AS [Sales],
           CASE WHEN @Orders = 0 THEN 0 ELSE CAST(@Sales / @Orders AS DECIMAL (12, 2)) END AS [AverageOrderValue],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 8) AS [Cancelled],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 11) AS [Rto],
           (SELECT COUNT(*) FROM @S WHERE [Status] = 7) AS [Delivered],
           @Delivered AS [DeliveredUnits], @Returned AS [ReturnedUnits],
           CASE WHEN @Delivered = 0 THEN 0 ELSE CAST(100.0 * @Returned / @Delivered AS DECIMAL (6, 2)) END AS [ReturnRatePercent],
           (SELECT [Rating] FROM [sellers].[Sellers] WHERE [Id] = @SellerId) AS [Rating];

    SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, s.[CreatedAt]) AS DATE) AS [Day], COUNT(DISTINCT s.[Id]) AS [Orders],
           ISNULL(SUM(CASE WHEN oi.[Status] <> 8 THEN oi.[Qty] END), 0) AS [Units],
           ISNULL(SUM(CASE WHEN oi.[Status] <> 8 THEN oi.[LineTotal] END), 0) AS [Sales]
    FROM @S s
    JOIN [ordering].[OrderItems] oi ON oi.[SellerOrderId] = s.[Id]
    GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, s.[CreatedAt]) AS DATE)
    ORDER BY [Day];

    SELECT
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 1) AS [ToAccept],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 2) AS [ToPack],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] IN (3, 4)) AS [ToShip],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] IN (5, 6)) AS [InTransit],
        (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [SellerId] = @SellerId AND [Status] IN (1, 2, 4, 5, 6, 9)) AS [OpenReturns],
        (SELECT COUNT(*) FROM [reviews].[ProductQuestions]
         WHERE [SellerId] = @SellerId AND [Status] = 1 AND [AnswerCount] = 0) AS [QuestionsToAnswer];

    SELECT TOP (5) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue],
           SUM(oi.[ReturnedQty]) AS [ReturnedUnits]
    FROM [ordering].[OrderItems] oi JOIN @S s ON s.[Id] = oi.[SellerOrderId]
    WHERE oi.[Status] <> 8
    GROUP BY oi.[ProductId]
    ORDER BY SUM(oi.[LineTotal]) DESC, oi.[ProductId];
END
GO
