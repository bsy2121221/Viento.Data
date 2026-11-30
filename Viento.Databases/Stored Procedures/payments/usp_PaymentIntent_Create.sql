-- Creates the payment intent for a checkout session, or returns the existing one (idempotent on the session), so
-- clicking "Pay" twice or retrying after a failed attempt reuses the same gateway order.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Create]
    @IntentId          UNIQUEIDENTIFIER,
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @UserId            BIGINT,
    @Gateway           VARCHAR (20),
    @Amount            DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Key VARCHAR (64) = CONVERT(VARCHAR (36), @CheckoutSessionId);

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [payments].[PaymentIntents] WITH (UPDLOCK, HOLDLOCK) WHERE [IdempotencyKey] = @Key)
        INSERT INTO [payments].[PaymentIntents] ([IntentId], [CheckoutSessionId], [UserId], [Gateway], [Amount], [Status], [IdempotencyKey])
        VALUES (@IntentId, @CheckoutSessionId, @UserId, @Gateway, @Amount, 1, @Key);

    COMMIT;

    SELECT [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode], [Status],
           [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [IdempotencyKey] = @Key AND [UserId] = @UserId;
END
GO
