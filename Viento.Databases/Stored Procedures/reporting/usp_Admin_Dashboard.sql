-- Admin dashboard for orders placed in [@From, @To) (UTC). Days are grouped in local time (@UtcOffsetMinutes, IST = 330).
-- Result sets:
--   1) KPIs: orders, units, GMV (what buyers were charged), cancelled and returned value, net sales, average order value,
--      buyers and first-time buyers, active sellers, return rate (units), commission + GST and TCS posted in the period
--   2) per day: orders, GMV
--   3) seller orders by status
--   4) by payment method (1 COD, 2 Online)
--   5) top 5 products by revenue, 6) top 5 sellers by GMV
--   7) work waiting now (sellers to review, products to approve, open returns, tickets, refunds, settlements ...)
-- Reporting procedure: reads every module (read only).
CREATE OR ALTER PROCEDURE [reporting].[usp_Admin_Dashboard]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @O TABLE ([Id] BIGINT PRIMARY KEY, [UserId] BIGINT, [PaymentMethod] TINYINT, [GrandTotal] DECIMAL (12, 2),
                      [ItemCount] INT, [PlacedAt] DATETIME2 (3));
    INSERT INTO @O
    SELECT o.[Id], o.[UserId], o.[PaymentMethod], o.[GrandTotal], o.[ItemCount], o.[PlacedAt]
    FROM [ordering].[Orders] o
    WHERE o.[PlacedAt] >= @From AND o.[PlacedAt] < @To;

    DECLARE @Gmv DECIMAL (14, 2) = ISNULL((SELECT SUM([GrandTotal]) FROM @O), 0);
    DECLARE @Orders INT = (SELECT COUNT(*) FROM @O);
    DECLARE @Cancelled DECIMAL (14, 2) = ISNULL((SELECT SUM(c.[Amount]) FROM [ordering].[Cancellations] c JOIN @O o ON o.[Id] = c.[OrderId]), 0);
    DECLARE @Returned DECIMAL (14, 2) = ISNULL((SELECT SUM(r.[RefundAmount]) FROM [ordering].[ReturnRequests] r JOIN @O o ON o.[Id] = r.[OrderId]
                                                WHERE r.[Type] = 1 AND r.[Status] NOT IN (3, 8)), 0);
    DECLARE @DeliveredUnits INT = ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId]
                                          WHERE oi.[Status] IN (7, 9, 10)), 0);
    DECLARE @ReturnedUnits INT = ISNULL((SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri
                                         JOIN [ordering].[ReturnRequests] r ON r.[Id] = ri.[ReturnRequestId]
                                         JOIN @O o ON o.[Id] = r.[OrderId]
                                         WHERE r.[Status] NOT IN (3, 8)), 0);

    SELECT @Orders AS [Orders],
           ISNULL((SELECT SUM(oi.[Qty]) FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId] WHERE oi.[Status] <> 8), 0) AS [Units],
           @Gmv AS [Gmv], @Cancelled AS [CancelledValue], @Returned AS [ReturnedValue],
           @Gmv - @Cancelled - @Returned AS [NetSales],
           CASE WHEN @Orders = 0 THEN 0 ELSE CAST(@Gmv / @Orders AS DECIMAL (12, 2)) END AS [AverageOrderValue],
           (SELECT COUNT(DISTINCT [UserId]) FROM @O) AS [Buyers],
           (SELECT COUNT(*) FROM (SELECT o.[UserId] FROM @O o GROUP BY o.[UserId]
                                  HAVING NOT EXISTS (SELECT 1 FROM [ordering].[Orders] p WHERE p.[UserId] = o.[UserId] AND p.[PlacedAt] < @From)) f) AS [NewBuyers],
           (SELECT COUNT(DISTINCT so.[SellerId]) FROM [ordering].[SellerOrders] so JOIN @O o ON o.[Id] = so.[OrderId]) AS [ActiveSellers],
           @DeliveredUnits AS [DeliveredUnits], @ReturnedUnits AS [ReturnedUnits],
           CASE WHEN @DeliveredUnits = 0 THEN 0 ELSE CAST(100.0 * @ReturnedUnits / @DeliveredUnits AS DECIMAL (6, 2)) END AS [ReturnRatePercent],
           ISNULL((SELECT SUM([Commission]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= @From AND [PostedAt] < @To), 0) AS [CommissionEarned],
           ISNULL((SELECT SUM([Tcs]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= @From AND [PostedAt] < @To), 0) AS [TcsCollected];

    SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE) AS [Day], COUNT(*) AS [Orders], SUM(o.[GrandTotal]) AS [Gmv]
    FROM @O o
    GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, o.[PlacedAt]) AS DATE)
    ORDER BY [Day];

    SELECT so.[Status], COUNT(*) AS [Count]
    FROM [ordering].[SellerOrders] so JOIN @O o ON o.[Id] = so.[OrderId]
    GROUP BY so.[Status]
    ORDER BY so.[Status];

    SELECT o.[PaymentMethod], COUNT(*) AS [Orders], SUM(o.[GrandTotal]) AS [Amount]
    FROM @O o
    GROUP BY o.[PaymentMethod]
    ORDER BY o.[PaymentMethod];

    SELECT TOP (5) oi.[ProductId], MAX(oi.[ProductName]) AS [ProductName], MAX(oi.[ProductSlug]) AS [ProductSlug],
           MAX(oi.[ImageUrl]) AS [ImageUrl], SUM(oi.[Qty]) AS [Units], SUM(oi.[LineTotal]) AS [Revenue]
    FROM [ordering].[OrderItems] oi JOIN @O o ON o.[Id] = oi.[OrderId]
    WHERE oi.[Status] <> 8
    GROUP BY oi.[ProductId]
    ORDER BY SUM(oi.[LineTotal]) DESC, oi.[ProductId];

    SELECT TOP (5) so.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], COUNT(*) AS [Orders],
           SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) AS [Gmv], s.[Rating]
    FROM [ordering].[SellerOrders] so
    JOIN @O o ON o.[Id] = so.[OrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = so.[SellerId]
    GROUP BY so.[SellerId], s.[SellerCode], s.[StoreName], s.[Rating]
    ORDER BY SUM(CASE WHEN so.[Status] <> 8 THEN so.[Total] ELSE 0 END) DESC, so.[SellerId];

    SELECT
        (SELECT COUNT(*) FROM [sellers].[Sellers] WHERE [Status] IN (2, 3)) AS [SellersToReview],
        (SELECT COUNT(*) FROM [catalog].[Products] WHERE [Status] = 2) AS [ProductsToApprove],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [Status] = 1) AS [OrdersAwaitingAcceptance],
        (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [Status] IN (1, 2, 4, 5, 6, 9)) AS [OpenReturns],
        (SELECT COUNT(*) FROM [payments].[Refunds] WHERE [Status] IN (1, 4)) AS [RefundsToProcess],
        (SELECT COUNT(*) FROM [payments].[PaymentIntents] WHERE [Status] = 5) AS [PaidNotPlaced],
        (SELECT COUNT(*) FROM [support].[Tickets] WHERE [Status] IN (1, 2)) AS [OpenTickets],
        (SELECT COUNT(*) FROM [reviews].[Reviews] WHERE [Status] = 1 AND [IsDeleted] = 0) AS [ReviewsToModerate],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [Status] = 1) AS [SettlementsToPay],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 1), 0) AS [SettlementsToPayAmount],
        ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] IS NULL), 0) AS [CodNotRemitted];
END
GO
