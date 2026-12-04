-- One refund by id, or by the gateway refund id (refund webhooks).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_Get]
    @Id              BIGINT      = NULL,
    @GatewayRefundId VARCHAR (64) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[RefundNumber], r.[IdempotencyKey], r.[OrderId], r.[OrderNumber], r.[UserId], r.[PaymentIntentId], r.[Gateway],
           r.[GatewayPaymentId], r.[Method], r.[Amount], r.[Reason], r.[RefType], r.[RefId], r.[Status], r.[GatewayRefundId],
           r.[BankHolderName], r.[BankAccountEncrypted], r.[BankAccountLast4], r.[BankIfsc], r.[UtrNumber], r.[Attempts], r.[LastError],
           r.[CreatedBy], r.[CreatedAt], r.[ProcessedAt], r.[CompletedAt], r.[UpdatedAt]
    FROM [payments].[Refunds] r
    WHERE (@Id IS NOT NULL AND r.[Id] = @Id)
       OR (@Id IS NULL AND @GatewayRefundId IS NOT NULL AND r.[GatewayRefundId] = @GatewayRefundId);
END
GO
