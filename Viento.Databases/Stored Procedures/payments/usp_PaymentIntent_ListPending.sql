-- Reconciliation job: intents still waiting for payment that are older than @MinAgeSeconds (the webhook may have been
-- missed) and younger than @MaxAgeHours, oldest first. Intents older than @MaxAgeHours are marked Expired.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_ListPending]
    @MinAgeSeconds INT = 120,
    @MaxAgeHours   INT = 24,
    @Top           INT = 50
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    UPDATE [payments].[PaymentIntents]
    SET [Status] = 4, [UpdatedAt] = @Now
    WHERE [Status] = 1 AND [CreatedAt] < DATEADD(HOUR, -@MaxAgeHours, @Now);

    SELECT TOP (@Top) [Id], [IntentId], [CheckoutSessionId], [UserId], [OrderId], [Gateway], [GatewayOrderId], [Amount], [CurrencyCode],
           [Status], [LastError], [PaidAt], [CreatedAt]
    FROM [payments].[PaymentIntents]
    WHERE [Status] = 1 AND [GatewayOrderId] IS NOT NULL
      AND [CreatedAt] < DATEADD(SECOND, -@MinAgeSeconds, @Now)
    ORDER BY [CreatedAt];
END
GO
