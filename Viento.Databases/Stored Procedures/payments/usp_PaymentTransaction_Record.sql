-- Records a payment attempt reported by the gateway (webhook or status fetch): 1 = Authorized, 2 = Captured, 3 = Failed.
-- The same payment reported again updates the row; a captured payment is never downgraded.
-- When the attempt failed, the error is also kept on the intent so the buyer can be told why.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentTransaction_Record]
    @IntentId         BIGINT,
    @GatewayPaymentId VARCHAR (64),
    @Method           VARCHAR (20)    = NULL,
    @Amount           DECIMAL (12, 2),
    @Status           TINYINT,
    @ErrorCode        VARCHAR (60)    = NULL,
    @ErrorDescription NVARCHAR (500)  = NULL,
    @RawResponse      NVARCHAR (MAX)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Status NOT IN (1, 2, 3)
        THROW 58400, N'Payments.InvalidStatus|Invalid payment status.', 1;

    BEGIN TRAN;

    UPDATE [payments].[PaymentTransactions] WITH (UPDLOCK, HOLDLOCK)
    SET [Status] = CASE WHEN [Status] = 2 THEN 2 ELSE @Status END,
        [Method] = ISNULL(@Method, [Method]),
        [Amount] = @Amount,
        [ErrorCode] = CASE WHEN [Status] = 2 THEN [ErrorCode] ELSE @ErrorCode END,
        [ErrorDescription] = CASE WHEN [Status] = 2 THEN [ErrorDescription] ELSE @ErrorDescription END,
        [RawResponse] = ISNULL(@RawResponse, [RawResponse]),
        [UpdatedAt] = @Now
    WHERE [IntentId] = @IntentId AND [GatewayPaymentId] = @GatewayPaymentId;

    IF @@ROWCOUNT = 0
        INSERT INTO [payments].[PaymentTransactions]
            ([IntentId], [GatewayPaymentId], [Method], [Amount], [Status], [ErrorCode], [ErrorDescription], [RawResponse], [CreatedAt])
        VALUES (@IntentId, @GatewayPaymentId, @Method, @Amount, @Status, @ErrorCode, @ErrorDescription, @RawResponse, @Now);

    IF @Status = 3
        UPDATE [payments].[PaymentIntents]
        SET [LastError] = LEFT(ISNULL(@ErrorDescription, N'The payment failed.'), 500), [UpdatedAt] = @Now
        WHERE [Id] = @IntentId AND [Status] = 1;

    COMMIT;
END
GO
