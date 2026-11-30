-- The buyer chose online payment: marks the session PaymentPending and keeps it (and its stock) for @ExpiresAt.
-- Can be called again (retry). Fails if the session is completed, cancelled or already expired.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_StartPayment]
    @SessionId UNIQUEIDENTIFIER,
    @UserId    BIGINT,
    @ExpiresAt DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    DECLARE @Status TINYINT, @CurrentExpiry DATETIME2 (3);
    SELECT @Status = [Status], @CurrentExpiry = [ExpiresAt]
    FROM [ordering].[CheckoutSessions] WITH (UPDLOCK, HOLDLOCK)
    WHERE [SessionId] = @SessionId AND [UserId] = @UserId;

    IF @Status IS NULL
        THROW 57404, N'Ordering.SessionNotFound|This checkout was not found. Please start again from your cart.', 1;
    IF @Status = 3
        THROW 57409, N'Ordering.SessionCompleted|This order has already been placed.', 1;
    IF @Status IN (4, 5) OR @CurrentExpiry <= @Now
        THROW 57409, N'Ordering.SessionExpired|This checkout has expired. Please review your cart and try again.', 1;

    UPDATE [ordering].[CheckoutSessions]
    SET [Status] = 2, [PaymentMethod] = 2,
        [ExpiresAt] = CASE WHEN [ExpiresAt] > @ExpiresAt THEN [ExpiresAt] ELSE @ExpiresAt END,
        [UpdatedAt] = @Now
    WHERE [SessionId] = @SessionId;

    COMMIT;
END
GO
