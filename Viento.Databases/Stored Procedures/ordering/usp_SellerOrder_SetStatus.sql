-- Moves a seller order (and its active lines) to a new fulfilment status, records the history and refreshes the order.
-- @AllowedFrom lists the statuses the move is allowed from (e.g. '1' for accept, '5,6' for delivered); the API decides
-- the rules per action, this procedure enforces them under a lock. Moving to the status it already has does nothing
-- and returns Changed = 0 (a replayed tracking webhook is harmless).
-- Packing (3) stores the parcel weight and size. ReadyToShip -> Packed (a cancelled shipment) clears ReadyToShipAt.
-- Lines that are cancelled (8) or in a return (9, 10) keep their own status.
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_SetStatus]
    @SellerOrderId BIGINT,
    @AllowedFrom   VARCHAR (40),
    @ToStatus      TINYINT,
    @Note          NVARCHAR (500) = NULL,
    @WeightGrams   INT            = NULL,
    @LengthCm      DECIMAL (6, 1) = NULL,
    @BreadthCm     DECIMAL (6, 1) = NULL,
    @HeightCm      DECIMAL (6, 1) = NULL,
    @ByUserId      BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OrderId BIGINT;

    IF @ToStatus NOT IN (2, 3, 4, 5, 6, 7, 11)
        THROW 57400, N'Ordering.InvalidStatus|Unsupported order status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OrderId = [OrderId]
    FROM [ordering].[SellerOrders] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @SellerOrderId;

    IF @From IS NULL
        THROW 57404, N'Ordering.SellerOrderNotFound|Order not found.', 1;

    IF @From = @ToStatus
    BEGIN
        COMMIT;
        SELECT @SellerOrderId AS [SellerOrderId], @OrderId AS [OrderId], @From AS [FromStatus], @ToStatus AS [ToStatus],
               CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
    BEGIN
        DECLARE @Message NVARCHAR (400) = N'Ordering.InvalidStatus|This order is '
            + CHOOSE(@From, N'placed', N'confirmed', N'packed', N'ready to ship', N'shipped', N'out for delivery', N'delivered',
                     N'cancelled', N'in return', N'returned', N'returned to the seller')
            + N', so this step is not possible now.';
        THROW 57409, @Message, 1;
    END

    IF @ToStatus = 3 AND (@WeightGrams IS NULL OR @WeightGrams <= 0 OR @LengthCm <= 0 OR @BreadthCm <= 0 OR @HeightCm <= 0)
        THROW 57400, N'Ordering.ParcelRequired|Enter the packed parcel weight and size.', 1;

    UPDATE [ordering].[SellerOrders]
    SET [Status] = @ToStatus,
        [AcceptedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [AcceptedAt] END,
        [PackedAt] = CASE WHEN @ToStatus = 3 THEN @Now ELSE [PackedAt] END,
        [ReadyToShipAt] = CASE WHEN @ToStatus = 4 THEN @Now WHEN @ToStatus = 3 THEN NULL ELSE [ReadyToShipAt] END,
        [ShippedAt] = CASE WHEN @ToStatus = 5 AND [ShippedAt] IS NULL THEN @Now ELSE [ShippedAt] END,
        [DeliveredAt] = CASE WHEN @ToStatus = 7 THEN @Now ELSE [DeliveredAt] END,
        [WeightGrams] = ISNULL(@WeightGrams, [WeightGrams]),
        [LengthCm] = ISNULL(@LengthCm, [LengthCm]),
        [BreadthCm] = ISNULL(@BreadthCm, [BreadthCm]),
        [HeightCm] = ISNULL(@HeightCm, [HeightCm]),
        [UpdatedAt] = @Now
    WHERE [Id] = @SellerOrderId;

    UPDATE [ordering].[OrderItems]
    SET [Status] = @ToStatus, [UpdatedAt] = @Now
    WHERE [SellerOrderId] = @SellerOrderId AND [Status] NOT IN (8, 9, 10);

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, @From, @ToStatus, @Note, @ByUserId, @Now);

    EXEC [ordering].[usp_Order_RefreshStatus] @OrderId = @OrderId;

    COMMIT;

    SELECT @SellerOrderId AS [SellerOrderId], @OrderId AS [OrderId], @From AS [FromStatus], @ToStatus AS [ToStatus],
           CAST(1 AS BIT) AS [Changed];
END
GO
