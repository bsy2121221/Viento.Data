-- Final state of an intent after a captured payment: 2 = Paid (with the placed OrderId) or 5 = PaidNotPlaced (the money
-- was captured but the order could not be placed; needs a refund). A Paid intent is never changed again, so the call
-- is safe to repeat. Run Paid in the same transaction as the order placement.
CREATE OR ALTER PROCEDURE [payments].[usp_PaymentIntent_Complete]
    @Id        BIGINT,
    @Status    TINYINT,
    @OrderId   BIGINT         = NULL,
    @LastError NVARCHAR (500) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (2, 5) OR (@Status = 2 AND @OrderId IS NULL)
        THROW 58400, N'Payments.InvalidStatus|Invalid payment completion.', 1;

    UPDATE [payments].[PaymentIntents]
    SET [Status] = @Status,
        [OrderId] = ISNULL(@OrderId, [OrderId]),
        [PaidAt] = ISNULL([PaidAt], SYSUTCDATETIME()),
        [LastError] = CASE WHEN @Status = 5 THEN @LastError ELSE NULL END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id AND [Status] <> 2;
END
GO
