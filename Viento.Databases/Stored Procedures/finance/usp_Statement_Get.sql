-- A seller's account statement for [@From, @To) (UTC): 1) the opening balance (all entries before @From), the period
-- totals by entry type and the closing balance, 2) every entry of the period, oldest first, with the running balance,
-- 3) the seller (name, code, GSTIN, PAN) for the statement header.
-- Reads sellers.Sellers and sellers.SellerBusinessDetails for the header (display read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_Statement_Get]
    @SellerId BIGINT,
    @From     DATETIME2 (3),
    @To       DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    IF @To <= @From
        THROW 62400, N'Finance.InvalidPeriod|The end date must be after the start date.', 1;

    DECLARE @Opening DECIMAL (14, 2) = ISNULL((SELECT SUM([Amount]) FROM [finance].[SellerLedger]
                                               WHERE [SellerId] = @SellerId AND [CreatedAt] < @From), 0);

    SELECT @Opening AS [OpeningBalance],
           ISNULL(SUM(CASE WHEN [EntryType] = 1 THEN [Amount] END), 0) AS [Sales],
           ISNULL(SUM(CASE WHEN [EntryType] = 2 THEN [Amount] END), 0) AS [Refunds],
           ISNULL(SUM(CASE WHEN [EntryType] = 3 THEN [Amount] END), 0) AS [Commission],
           ISNULL(SUM(CASE WHEN [EntryType] = 4 THEN [Amount] END), 0) AS [CommissionGst],
           ISNULL(SUM(CASE WHEN [EntryType] = 5 THEN [Amount] END), 0) AS [Tcs],
           ISNULL(SUM(CASE WHEN [EntryType] = 6 THEN [Amount] END), 0) AS [Shipping],
           ISNULL(SUM(CASE WHEN [EntryType] = 7 THEN [Amount] END), 0) AS [Adjustments],
           ISNULL(SUM(CASE WHEN [EntryType] = 8 THEN [Amount] END), 0) AS [Payouts],
           @Opening + ISNULL(SUM([Amount]), 0) AS [ClosingBalance],
           COUNT(*) AS [EntryCount]
    FROM [finance].[SellerLedger]
    WHERE [SellerId] = @SellerId AND [CreatedAt] >= @From AND [CreatedAt] < @To;

    SELECT l.[Id], l.[SellerId], l.[EntryType], l.[Amount],
           @Opening + SUM(l.[Amount]) OVER (ORDER BY l.[CreatedAt], l.[Id] ROWS UNBOUNDED PRECEDING) AS [Balance],
           l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId], l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn],
           l.[SettlementId], st.[SettlementNumber], st.[Status] AS [SettlementStatus], l.[CreatedAt]
    FROM [finance].[SellerLedger] l
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE l.[SellerId] = @SellerId AND l.[CreatedAt] >= @From AND l.[CreatedAt] < @To
    ORDER BY l.[CreatedAt], l.[Id];

    SELECT s.[Id] AS [SellerId], s.[SellerCode], s.[StoreName], bd.[LegalName], bd.[Gstin], bd.[Pan]
    FROM [sellers].[Sellers] s
    LEFT JOIN [sellers].[SellerBusinessDetails] bd ON bd.[SellerId] = s.[Id]
    WHERE s.[Id] = @SellerId;
END
GO
