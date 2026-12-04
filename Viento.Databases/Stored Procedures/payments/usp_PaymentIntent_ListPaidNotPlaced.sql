-- Online payments that were captured but could not become an order (status 5, PaidNotPlaced), with the captured
-- gateway payment and any refund already created for them. Shown to the admin so the money is sent back.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_ListPaidNotPlaced]
    @Top INT = 100
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@Top) i.[Id], i.[IntentId], i.[UserId], i.[Gateway], i.[GatewayOrderId], i.[Amount], i.[LastError], i.[CreatedAt],
           t.[GatewayPaymentId], t.[Method] AS [PaymentMethodName],
           r.[Id] AS [RefundId], r.[RefundNumber], r.[Status] AS [RefundStatus]
    FROM [payments].[PaymentIntents] i
    OUTER APPLY (SELECT TOP (1) pt.[GatewayPaymentId], pt.[Method]
                 FROM [payments].[PaymentTransactions] pt
                 WHERE pt.[IntentId] = i.[Id] AND pt.[Status] = 2 ORDER BY pt.[Id] DESC) t
    LEFT JOIN [payments].[Refunds] r ON r.[RefType] = 'PaidNotPlaced' AND r.[RefId] = i.[Id]
    WHERE i.[Status] = 5
    ORDER BY i.[CreatedAt] DESC;
END
GO
