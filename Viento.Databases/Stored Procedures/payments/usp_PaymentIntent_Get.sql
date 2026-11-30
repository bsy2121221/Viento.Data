-- A payment intent by public id (@IntentId), by gateway order (@Gateway + @GatewayOrderId) or by order (@OrderId).
-- @UserId restricts it to that buyer. Result 1: the intent. Result 2: its payment attempts, newest first.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Get]
    @IntentId       UNIQUEIDENTIFIER = NULL,
    @Gateway        VARCHAR (20)     = NULL,
    @GatewayOrderId VARCHAR (64)     = NULL,
    @OrderId        BIGINT           = NULL,
    @UserId         BIGINT           = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
        (SELECT TOP (1) [Id] FROM [payments].[PaymentIntents]
         WHERE ((@IntentId IS NOT NULL AND [IntentId] = @IntentId)
             OR (@IntentId IS NULL AND @GatewayOrderId IS NOT NULL AND [Gateway] = @Gateway AND [GatewayOrderId] = @GatewayOrderId)
             OR (@IntentId IS NULL AND @GatewayOrderId IS NULL AND @OrderId IS NOT NULL AND [OrderId] = @OrderId))
           AND (@UserId IS NULL OR [UserId] = @UserId)
         ORDER BY [Id] DESC);

    SELECT [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode], [Status],
           [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [Id] = @Id;

    SELECT [GatewayPaymentId], [Method], [Amount], [Status], [ErrorCode], [ErrorDescription], [CreatedAt], [UpdatedAt]
    FROM [payments].[PaymentTransactions]
    WHERE [IntentId] = @Id
    ORDER BY [Id] DESC;
END
GO
