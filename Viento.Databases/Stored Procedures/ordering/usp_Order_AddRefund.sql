-- Records a completed refund on the order: RefundedTotal goes up and PaymentStatus becomes Refunded (3) once the
-- whole amount paid is back with the buyer, otherwise PartiallyRefunded (4). Called when a refund completes.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_AddRefund]
    @OrderId BIGINT,
    @Amount  DECIMAL (12, 2)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Amount <= 0
        THROW 57400, N'Ordering.InvalidRefund|The refund amount must be positive.', 1;

    UPDATE [ordering].[Orders]
    SET [RefundedTotal] = [RefundedTotal] + @Amount,
        [PaymentStatus] = CASE WHEN [RefundedTotal] + @Amount >= [GrandTotal] THEN 3 ELSE 4 END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @OrderId AND [PaymentStatus] IN (2, 3, 4);

    IF @@ROWCOUNT = 0
        THROW 57409, N'Ordering.NotPaid|This order has not been paid, so nothing can be refunded.', 1;
END
GO
