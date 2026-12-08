-- A seller's money summary at @Now (UTC):
--   Available    = unsettled entries that can be settled now (AvailableOn <= @Now)
--   OnHold       = unsettled entries still inside the hold period (AvailableOn > @Now), with the next release date
--   InSettlement = generated settlements waiting for the bank transfer
--   PaidTotal    = all paid settlements; LastPaid* = the latest one
--   Lifetime sales, refunds, commission and TCS from the postings.
--   AwaitingPosting* = delivered seller orders still inside the return window (not in the ledger yet); reads
--   ordering.SellerOrders (finance read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_Balance]
    @SellerId BIGINT,
    @Now      DATETIME2 (3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Now = ISNULL(@Now, SYSUTCDATETIME());

    SELECT
        @SellerId AS [SellerId],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] <= @Now), 0) AS [Available],
        ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] > @Now), 0) AS [OnHold],
        (SELECT MIN([AvailableOn]) FROM [finance].[SellerLedger] WHERE [SellerId] = @SellerId AND [SettlementId] IS NULL AND [AvailableOn] > @Now) AS [NextReleaseAt],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 1), 0) AS [InSettlement],
        (SELECT COUNT(*) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 1) AS [PendingSettlementCount],
        ISNULL((SELECT SUM([NetAmount]) FROM [finance].[Settlements] WHERE [SellerId] = @SellerId AND [Status] = 2), 0) AS [PaidTotal],
        p.[NetAmount] AS [LastPaidAmount], p.[PaidAt] AS [LastPaidAt], p.[SettlementNumber] AS [LastSettlementNumber],
        ISNULL(t.[SaleAmount], 0) AS [LifetimeSales], ISNULL(t.[RefundAmount], 0) AS [LifetimeRefunds],
        ISNULL(t.[Commission], 0) AS [LifetimeCommission], ISNULL(t.[CommissionGst], 0) AS [LifetimeCommissionGst],
        ISNULL(t.[Tcs], 0) AS [LifetimeTcs], ISNULL(t.[PostedOrders], 0) AS [PostedOrders],
        (SELECT COUNT(*) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 7 AND [NetPayable] IS NULL) AS [AwaitingPostingOrders],
        ISNULL((SELECT SUM([Total]) FROM [ordering].[SellerOrders] WHERE [SellerId] = @SellerId AND [Status] = 7 AND [NetPayable] IS NULL), 0) AS [AwaitingPostingValue]
    FROM (SELECT 1 AS [x]) d
    OUTER APPLY (SELECT TOP (1) [NetAmount], [PaidAt], [SettlementNumber] FROM [finance].[Settlements]
                 WHERE [SellerId] = @SellerId AND [Status] = 2 ORDER BY [PaidAt] DESC, [Id] DESC) p
    OUTER APPLY (SELECT SUM([SaleAmount]) AS [SaleAmount], SUM([RefundAmount]) AS [RefundAmount], SUM([Commission]) AS [Commission],
                        SUM([CommissionGst]) AS [CommissionGst], SUM([Tcs]) AS [Tcs], COUNT(*) AS [PostedOrders]
                 FROM [finance].[SellerOrderPostings] WHERE [SellerId] = @SellerId) t;
END
GO
