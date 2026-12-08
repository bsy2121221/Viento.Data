-- Admin finance overview at @Now (UTC): what VIENTO owes sellers and what is waiting.
-- Result 1: totals. Result 2: the sellers with the largest unsettled balance (@Top).
-- Reads sellers.Sellers and ordering.SellerOrders (delivered orders not yet posted) for display (see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Finance_Overview]
    @Now DATETIME2 (3) = NULL,
    @Top INT           = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    SELECT
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SettlementId] IS NULL AND [AvailableOn] <= @Now), 0) AS [AvailableToSettle],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SettlementId] IS NULL AND [AvailableOn] > @Now), 0) AS [OnHold],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 1), 0) AS [PendingPayoutAmount],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [Status] = 1) AS [PendingPayoutCount],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [Status] = 2 AND [PaidAt] >= DATEADD(DAY, -30, @Now)), 0) AS [PaidLast30Days],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [Status] = 7 AND [NetPayable] IS NULL) AS [DeliveredAwaitingPosting],
        ISNULL((SELECT SUM([Commission]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= DATEADD(DAY, -30, @Now)), 0) AS [CommissionLast30Days],
        ISNULL((SELECT SUM([Tcs]) FROM [finance].[SellerOrderPostings] WHERE [PostedAt] >= DATEADD(DAY, -30, @Now)), 0) AS [TcsLast30Days];

    SELECT TOP (@Top) l.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName],
           SUM(CASE WHEN l.[AvailableOn] <= @Now THEN l.[Amount] ELSE 0 END) AS [Available],
           SUM(CASE WHEN l.[AvailableOn] > @Now THEN l.[Amount] ELSE 0 END) AS [OnHold],
           MIN(CASE WHEN l.[AvailableOn] > @Now THEN l.[AvailableOn] END) AS [NextReleaseAt]
    FROM [finance].[SellerLedger] l
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    WHERE l.[SettlementId] IS NULL
    GROUP BY l.[SellerId], s.[SellerCode], s.[StoreName]
    ORDER BY SUM(l.[Amount]) DESC;
END
GO
