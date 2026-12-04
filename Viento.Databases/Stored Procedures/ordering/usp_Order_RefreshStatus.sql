-- Recalculates an order's summary status from its seller orders. Called by the fulfilment, cancellation and return
-- procedures inside their transaction (not by the API directly).
-- Rules: every seller order cancelled -> Cancelled (8). Otherwise the least advanced seller order that is not
-- cancelled, RTO or delivered; if every active parcel is delivered -> Delivered (7); if every active parcel is RTO -> Rto (11).
-- Cash on delivery: the order becomes Paid once every parcel still in the order has been delivered or cancelled.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_RefreshStatus]
    @OrderId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Total INT, @Active INT, @Remaining INT, @CodRemaining INT, @Rto INT, @MinStatus TINYINT;

    SELECT @Total = COUNT(*),
           @Active = SUM(CASE WHEN [Status] <> 8 THEN 1 ELSE 0 END),
           @Remaining = SUM(CASE WHEN [Status] NOT IN (7, 8, 11) THEN 1 ELSE 0 END),
           @CodRemaining = (SELECT COUNT(*) FROM [ordering].[SellerOrders] so
                             JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
                             WHERE so.[OrderId] = @OrderId AND o.[PaymentMethod] = 1 AND so.[Status] NOT IN (7, 8)),
           @Rto = SUM(CASE WHEN [Status] = 11 THEN 1 ELSE 0 END),
           @MinStatus = MIN(CASE WHEN [Status] NOT IN (7, 8, 11) THEN [Status] END)
    FROM [ordering].[SellerOrders]
    WHERE [OrderId] = @OrderId;

    DECLARE @New TINYINT = CASE
        WHEN ISNULL(@Total, 0) = 0 OR ISNULL(@Active, 0) = 0 THEN 8
        WHEN ISNULL(@Remaining, 0) = 0 AND @Rto > 0 THEN 11
        WHEN ISNULL(@Remaining, 0) = 0 THEN 7
        ELSE @MinStatus END;

    UPDATE [ordering].[Orders]
    SET [Status] = @New,
        [DeliveredAt] = CASE WHEN @New = 7 AND [DeliveredAt] IS NULL THEN @Now ELSE [DeliveredAt] END,
        [CancelledAt] = CASE WHEN @New = 8 AND [CancelledAt] IS NULL THEN @Now ELSE [CancelledAt] END,
        [PaymentStatus] = CASE WHEN [PaymentMethod] = 1 AND [PaymentStatus] = 1 AND ISNULL(@CodRemaining, 0) = 0 THEN 2 ELSE [PaymentStatus] END,
        [PaidAt] = CASE WHEN [PaymentMethod] = 1 AND [PaymentStatus] = 1 AND ISNULL(@CodRemaining, 0) = 0 THEN @Now ELSE [PaidAt] END,
        [UpdatedAt] = @Now
    WHERE [Id] = @OrderId;
END
GO
