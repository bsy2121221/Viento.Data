-- Creates a refund (status Pending). Idempotent on @IdempotencyKey: a second call returns the existing refund with
-- IsNew = 0. A refund to the original payment (Method 1) needs the payment intent and the captured gateway payment,
-- and all refunds of one payment together can never exceed the amount paid.
-- Result: Id, IsNew.
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_Create]
    @IdempotencyKey       VARCHAR (80),
    @OrderId              BIGINT          = NULL,
    @OrderNumber          VARCHAR (16)    = NULL,
    @UserId               BIGINT,
    @PaymentIntentId      BIGINT          = NULL,
    @Gateway              VARCHAR (20)    = NULL,
    @GatewayPaymentId     VARCHAR (64)    = NULL,
    @Method               TINYINT,
    @Amount               DECIMAL (12, 2),
    @Reason               NVARCHAR (300),
    @RefType              VARCHAR (20),
    @RefId                BIGINT          = NULL,
    @BankHolderName       NVARCHAR (150)  = NULL,
    @BankAccountEncrypted VARCHAR (1000)  = NULL,
    @BankAccountLast4     CHAR (4)        = NULL,
    @BankIfsc             CHAR (11)       = NULL,
    @CreatedBy            BIGINT          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Amount <= 0
        THROW 58400, N'Payments.InvalidRefund|The refund amount must be more than zero.', 1;
    IF @Method = 1 AND (@PaymentIntentId IS NULL OR @GatewayPaymentId IS NULL)
        THROW 58400, N'Payments.InvalidRefund|The original online payment was not found.', 1;

    BEGIN TRAN;

    DECLARE @ExistingId BIGINT = (SELECT [Id] FROM [payments].[Refunds] WITH (UPDLOCK, HOLDLOCK) WHERE [IdempotencyKey] = @IdempotencyKey);
    IF @ExistingId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT @ExistingId AS [Id], CAST(0 AS BIT) AS [IsNew];
        RETURN;
    END

    IF @Method = 1
    BEGIN
        DECLARE @Paid DECIMAL (12, 2) = (SELECT [Amount] FROM [payments].[PaymentIntents] WITH (UPDLOCK) WHERE [Id] = @PaymentIntentId);
        DECLARE @AlreadyRefunded DECIMAL (12, 2) =
            ISNULL((SELECT SUM([Amount]) FROM [payments].[Refunds] WITH (UPDLOCK)
                    WHERE [PaymentIntentId] = @PaymentIntentId AND [Status] <> 5), 0);
        IF @Paid IS NULL OR @AlreadyRefunded + @Amount > @Paid
            THROW 58409, N'Payments.RefundExceedsPayment|The refund is more than what is left of the payment.', 1;
    END

    INSERT INTO [payments].[Refunds]
        ([IdempotencyKey], [OrderId], [OrderNumber], [UserId], [PaymentIntentId], [Gateway], [GatewayPaymentId], [Method], [Amount],
         [Reason], [RefType], [RefId], [Status], [BankHolderName], [BankAccountEncrypted], [BankAccountLast4], [BankIfsc], [CreatedBy])
    VALUES
        (@IdempotencyKey, @OrderId, @OrderNumber, @UserId, @PaymentIntentId, @Gateway, @GatewayPaymentId, @Method, @Amount,
         @Reason, @RefType, @RefId, 1, @BankHolderName, @BankAccountEncrypted, @BankAccountLast4, @BankIfsc, @CreatedBy);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();
    COMMIT;

    SELECT @Id AS [Id], CAST(1 AS BIT) AS [IsNew];
END
GO
