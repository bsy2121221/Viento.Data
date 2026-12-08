-- Payments reconciliation for [@From, @To) (UTC), by local day (@UtcOffsetMinutes). Compare result 2 with the payment
-- gateway's settlement report (captured payments by payment id) and the courier COD remittance reports.
-- Result sets:
--   1) totals for the period
--   2) per day: captured online payments (count, amount), online orders paid (from ordering), gateway refunds and bank
--      refunds completed, COD collected and COD remitted
--   3) captured payments (one row per gateway payment id) with the order they paid; Issue says what does not match
--   4) exceptions: captured but no order, order paid online without a captured payment, amount mismatches, failed
--      refunds, COD cash not remitted after @CodRemitDays days
-- Reporting procedure: reads payments and ordering (read only).
CREATE OR ALTER PROCEDURE [reporting].[usp_Payments_Reconciliation]
    @From             DATETIME2 (3),
    @To               DATETIME2 (3),
    @UtcOffsetMinutes INT = 330,
    @CodRemitDays     INT = 15
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    -- Captured payments in the period (by capture time).
    DECLARE @Cap TABLE ([TransactionId] BIGINT PRIMARY KEY, [IntentId] BIGINT, [GatewayPaymentId] VARCHAR (64), [Method] VARCHAR (20),
                        [Amount] DECIMAL (12, 2), [CapturedAt] DATETIME2 (3), [Gateway] VARCHAR (20), [IntentAmount] DECIMAL (12, 2),
                        [IntentStatus] TINYINT, [OrderId] BIGINT);
    INSERT INTO @Cap
    SELECT t.[Id], t.[IntentId], t.[GatewayPaymentId], t.[Method], t.[Amount], ISNULL(t.[UpdatedAt], t.[CreatedAt]), i.[Gateway],
           i.[Amount], i.[Status], i.[OrderId]
    FROM [payments].[PaymentTransactions] t
    JOIN [payments].[PaymentIntents] i ON i.[Id] = t.[IntentId]
    WHERE t.[Status] = 2 AND ISNULL(t.[UpdatedAt], t.[CreatedAt]) >= @From AND ISNULL(t.[UpdatedAt], t.[CreatedAt]) < @To;

    DECLARE @Paid TABLE ([OrderId] BIGINT PRIMARY KEY, [OrderNumber] VARCHAR (16), [GrandTotal] DECIMAL (12, 2), [PaidAt] DATETIME2 (3));
    INSERT INTO @Paid
    SELECT o.[Id], o.[OrderNumber], o.[GrandTotal], o.[PaidAt]
    FROM [ordering].[Orders] o
    WHERE o.[PaymentMethod] = 2 AND o.[PaidAt] >= @From AND o.[PaidAt] < @To;

    DECLARE @Ref TABLE ([Id] BIGINT PRIMARY KEY, [Method] TINYINT, [Amount] DECIMAL (12, 2), [CompletedAt] DATETIME2 (3));
    INSERT INTO @Ref
    SELECT r.[Id], r.[Method], r.[Amount], r.[CompletedAt]
    FROM [payments].[Refunds] r
    WHERE r.[Status] = 3 AND r.[CompletedAt] >= @From AND r.[CompletedAt] < @To;

    SELECT (SELECT COUNT(*) FROM @Cap) AS [CapturedCount],
           ISNULL((SELECT SUM([Amount]) FROM @Cap), 0) AS [CapturedAmount],
           (SELECT COUNT(*) FROM @Paid) AS [OnlineOrders],
           ISNULL((SELECT SUM([GrandTotal]) FROM @Paid), 0) AS [OnlineOrdersAmount],
           ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 1), 0) AS [GatewayRefunds],
           ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 2), 0) AS [BankRefunds],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [CollectedAt] >= @From AND [CollectedAt] < @To), 0) AS [CodCollected],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] >= @From AND [RemittedAt] < @To), 0) AS [CodRemitted],
           ISNULL((SELECT SUM([Amount]) FROM [payments].[CodCollections] WHERE [RemittedAt] IS NULL), 0) AS [CodOutstanding],
           ISNULL((SELECT SUM([Amount]) FROM @Cap), 0) - ISNULL((SELECT SUM([Amount]) FROM @Ref WHERE [Method] = 1), 0) AS [NetGatewayAmount];

    ;WITH d AS
    (
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CapturedAt]) AS DATE) AS [Day], COUNT(*) AS [CapturedCount], SUM([Amount]) AS [CapturedAmount],
               0 AS [OnlineOrders], CAST(0 AS DECIMAL (14, 2)) AS [OnlineOrdersAmount], CAST(0 AS DECIMAL (14, 2)) AS [GatewayRefunds],
               CAST(0 AS DECIMAL (14, 2)) AS [BankRefunds], CAST(0 AS DECIMAL (14, 2)) AS [CodCollected], CAST(0 AS DECIMAL (14, 2)) AS [CodRemitted]
        FROM @Cap GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CapturedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [PaidAt]) AS DATE), 0, 0, COUNT(*), SUM([GrandTotal]), 0, 0, 0, 0
        FROM @Paid GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [PaidAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CompletedAt]) AS DATE), 0, 0, 0, 0,
               SUM(CASE WHEN [Method] = 1 THEN [Amount] ELSE 0 END), SUM(CASE WHEN [Method] = 2 THEN [Amount] ELSE 0 END), 0, 0
        FROM @Ref GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CompletedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CollectedAt]) AS DATE), 0, 0, 0, 0, 0, 0, SUM([Amount]), 0
        FROM [payments].[CodCollections] WHERE [CollectedAt] >= @From AND [CollectedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [CollectedAt]) AS DATE)
        UNION ALL
        SELECT CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [RemittedAt]) AS DATE), 0, 0, 0, 0, 0, 0, 0, SUM([Amount])
        FROM [payments].[CodCollections] WHERE [RemittedAt] >= @From AND [RemittedAt] < @To
        GROUP BY CAST(DATEADD(MINUTE, @UtcOffsetMinutes, [RemittedAt]) AS DATE)
    )
    SELECT [Day], SUM([CapturedCount]) AS [CapturedCount], SUM([CapturedAmount]) AS [CapturedAmount], SUM([OnlineOrders]) AS [OnlineOrders],
           SUM([OnlineOrdersAmount]) AS [OnlineOrdersAmount], SUM([GatewayRefunds]) AS [GatewayRefunds], SUM([BankRefunds]) AS [BankRefunds],
           SUM([CodCollected]) AS [CodCollected], SUM([CodRemitted]) AS [CodRemitted]
    FROM d
    GROUP BY [Day]
    ORDER BY [Day];

    SELECT c.[TransactionId], c.[Gateway], c.[GatewayPaymentId], c.[Method], c.[Amount], c.[CapturedAt], c.[IntentAmount],
           c.[IntentStatus], o.[OrderNumber], o.[GrandTotal] AS [OrderTotal],
           CASE WHEN c.[OrderId] IS NULL OR o.[Id] IS NULL THEN 'NoOrder'
                WHEN c.[Amount] <> c.[IntentAmount] OR c.[Amount] <> o.[GrandTotal] THEN 'AmountMismatch'
                ELSE NULL END AS [Issue]
    FROM @Cap c
    LEFT JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    ORDER BY c.[CapturedAt], c.[TransactionId];

    -- Exceptions (not limited to captured-in-period where noted).
    SELECT 'CapturedNoOrder' AS [Type], c.[GatewayPaymentId] AS [Reference], CAST(NULL AS VARCHAR (16)) AS [OrderNumber], c.[Amount],
           c.[CapturedAt] AS [At], N'Payment captured but no order was placed (refund it at Admin > Refunds > Paid, not placed).' AS [Detail]
    FROM @Cap c WHERE c.[OrderId] IS NULL
    UNION ALL
    SELECT 'AmountMismatch', c.[GatewayPaymentId], o.[OrderNumber], c.[Amount], c.[CapturedAt],
           N'Captured ' + CAST(c.[Amount] AS NVARCHAR (20)) + N' but the order total is ' + CAST(o.[GrandTotal] AS NVARCHAR (20)) + N'.'
    FROM @Cap c JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE c.[Amount] <> o.[GrandTotal]
    UNION ALL
    SELECT 'PaidNoCapture', CAST(NULL AS VARCHAR (64)), p.[OrderNumber], p.[GrandTotal], p.[PaidAt],
           N'Order marked paid online but no captured gateway payment is recorded.'
    FROM @Paid p
    WHERE NOT EXISTS (SELECT 1 FROM [payments].[PaymentIntents] i
                      JOIN [payments].[PaymentTransactions] t ON t.[IntentId] = i.[Id] AND t.[Status] = 2
                      WHERE i.[OrderId] = p.[OrderId])
    UNION ALL
    SELECT 'RefundFailed', r.[RefundNumber], r.[OrderNumber], r.[Amount], ISNULL(r.[UpdatedAt], r.[CreatedAt]),
           N'Refund failed: ' + ISNULL(r.[LastError], N'no detail')
    FROM [payments].[Refunds] r
    WHERE r.[Status] = 4
    UNION ALL
    SELECT 'CodNotRemitted', so.[SubOrderNumber], o.[OrderNumber], c.[Amount], c.[CollectedAt],
           N'Cash collected on ' + CONVERT(NVARCHAR (10), DATEADD(MINUTE, @UtcOffsetMinutes, c.[CollectedAt]), 23) + N' not yet remitted by the courier.'
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE c.[RemittedAt] IS NULL AND c.[CollectedAt] < DATEADD(DAY, -@CodRemitDays, @Now)
    ORDER BY [At];
END
GO
