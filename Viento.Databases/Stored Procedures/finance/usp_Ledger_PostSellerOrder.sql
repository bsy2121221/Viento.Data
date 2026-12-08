-- Posts the money of one delivered seller order to the seller ledger (called by the finance job in the same unit of
-- work as ordering.usp_SellerOrder_SetFinance). The API calculates the amounts and the entries; this procedure checks
-- that they add up and writes them once: a seller order that is already posted returns Posted = 0 and changes nothing.
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_PostSellerOrder]
    @SellerOrderId     BIGINT,
    @SellerId          BIGINT,
    @OrderId           BIGINT,
    @OrderNumber       VARCHAR (16),
    @SubOrderNumber    VARCHAR (20),
    @PlacedAt          DATETIME2 (3),
    @DeliveredAt       DATETIME2 (3),
    @ReturnWindowEndAt DATETIME2 (3),
    @SaleAmount        DECIMAL (12, 2),
    @RefundAmount      DECIMAL (12, 2),
    @TaxableValue      DECIMAL (12, 2),
    @Commission        DECIMAL (12, 2),
    @CommissionGst     DECIMAL (12, 2),
    @Tcs               DECIMAL (12, 2),
    @ShippingCredit    DECIMAL (12, 2),
    @NetAmount         DECIMAL (12, 2),
    @TcsPercent        DECIMAL (5, 2),
    @AvailableOn       DATETIME2 (3),
    @Detail            NVARCHAR (MAX) = NULL,
    @Entries           [finance].[LedgerEntryTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NetAmount <> @SaleAmount - @RefundAmount - @Commission - @CommissionGst - @Tcs + @ShippingCredit
        THROW 62400, N'Finance.TotalsMismatch|The posting amounts do not add up.', 1;
    IF ISNULL((SELECT SUM([Amount]) FROM @Entries), 0) <> @NetAmount
        THROW 62400, N'Finance.EntriesMismatch|The ledger entries do not add up to the net amount.', 1;
    IF EXISTS (SELECT 1 FROM @Entries WHERE [Amount] = 0 OR [EntryType] NOT IN (1, 2, 3, 4, 5, 6)
               OR ([EntryType] = 1 AND [Amount] < 0) OR ([EntryType] IN (2, 3, 4, 5) AND [Amount] > 0))
        THROW 62400, N'Finance.InvalidEntry|A ledger entry has the wrong type or sign.', 1;
    IF EXISTS (SELECT [EntryType] FROM @Entries GROUP BY [EntryType] HAVING COUNT(*) > 1)
        THROW 62400, N'Finance.DuplicateEntry|One entry of each type per seller order.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [finance].[SellerOrderPostings] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId)
    BEGIN
        COMMIT;
        SELECT CAST(0 AS BIT) AS [Posted], @SellerOrderId AS [SellerOrderId];
        RETURN;
    END

    INSERT INTO [finance].[SellerOrderPostings] ([SellerOrderId], [SellerId], [OrderId], [OrderNumber], [SubOrderNumber], [PlacedAt],
        [DeliveredAt], [ReturnWindowEndAt], [SaleAmount], [RefundAmount], [TaxableValue], [Commission], [CommissionGst], [Tcs],
        [ShippingCredit], [NetAmount], [TcsPercent], [Detail])
    VALUES (@SellerOrderId, @SellerId, @OrderId, @OrderNumber, @SubOrderNumber, @PlacedAt, @DeliveredAt, @ReturnWindowEndAt,
        @SaleAmount, @RefundAmount, @TaxableValue, @Commission, @CommissionGst, @Tcs, @ShippingCredit, @NetAmount, @TcsPercent, @Detail);

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [SellerOrderId],
                                          [OrderNumber], [SubOrderNumber], [AvailableOn])
    SELECT @SellerId, e.[EntryType], e.[Amount], e.[Description], 'SellerOrder', @SellerOrderId, @SellerOrderId,
           @OrderNumber, @SubOrderNumber, @AvailableOn
    FROM @Entries e
    ORDER BY e.[EntryType];

    COMMIT;

    SELECT CAST(1 AS BIT) AS [Posted], @SellerOrderId AS [SellerOrderId];
END
GO
