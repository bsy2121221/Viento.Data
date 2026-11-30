-- Stores the gateway's order id (e.g. Razorpay "order_...") once it has been created. Never overwrites an existing one.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_SetGatewayOrder]
    @Id             BIGINT,
    @GatewayOrderId VARCHAR (64)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [payments].[PaymentIntents]
    SET [GatewayOrderId] = @GatewayOrderId, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id AND [GatewayOrderId] IS NULL;

    SELECT [GatewayOrderId] FROM [payments].[PaymentIntents] WHERE [Id] = @Id;
END
GO
