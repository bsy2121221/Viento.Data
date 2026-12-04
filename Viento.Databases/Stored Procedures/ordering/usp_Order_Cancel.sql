-- Cancels order lines (in full) in one transaction: Cancellations rows, line status 8, and every seller order left
-- without an active line becomes Cancelled. History is recorded and the order status refreshed.
-- Which lines: @OrderItemIds when given; otherwise every active line of @SellerOrderId; otherwise of the whole order.
-- @UserId (buyer) restricts the call to the buyer's own order. @AllowedStatuses lists the seller order statuses in
-- which lines may still be cancelled (buyer: before packing is finished; seller/admin: until shipped).
-- RefundableAmount: for orders already paid online, the cancelled line totals plus the delivery fee of every seller
-- order that is now fully cancelled. 0 for cash on delivery (nothing has been collected yet).
-- Results: 1 summary, 2 cancelled lines (restock them), 3 seller orders that became cancelled.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_Cancel]
    @OrderId         BIGINT,
    @SellerOrderId   BIGINT                     = NULL,
    @OrderItemIds    [catalog].[IdListTvp] READONLY,
    @UserId          BIGINT                     = NULL,
    @AllowedStatuses VARCHAR (40),
    @RequestId       UNIQUEIDENTIFIER,
    @RequestedBy     TINYINT,
    @ReasonCode      VARCHAR (30),
    @Reason          NVARCHAR (500)             = NULL,
    @ByUserId        BIGINT                     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Owner BIGINT, @PaymentStatus TINYINT, @PaymentMethod TINYINT, @OrderNumber VARCHAR (16);

    BEGIN TRAN;

    SELECT @Owner = [UserId], @PaymentStatus = [PaymentStatus], @PaymentMethod = [PaymentMethod], @OrderNumber = [OrderNumber]
    FROM [ordering].[Orders] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @OrderId;

    IF @Owner IS NULL OR (@UserId IS NOT NULL AND @Owner <> @UserId)
        THROW 57404, N'Ordering.OrderNotFound|Order not found.', 1;

    DECLARE @Targets TABLE
    (
        [OrderItemId]   BIGINT PRIMARY KEY,
        [SellerOrderId] BIGINT,
        [VariantId]     BIGINT,
        [Qty]           INT,
        [LineTotal]     DECIMAL (12, 2),
        [ItemStatus]    TINYINT,
        [ProductName]   NVARCHAR (200),
        [SoStatus]      TINYINT
    );

    INSERT INTO @Targets ([OrderItemId], [SellerOrderId], [VariantId], [Qty], [LineTotal], [ItemStatus], [ProductName], [SoStatus])
    SELECT oi.[Id], oi.[SellerOrderId], oi.[VariantId], oi.[Qty], oi.[LineTotal], oi.[Status], oi.[ProductName], so.[Status]
    FROM [ordering].[OrderItems] oi WITH (UPDLOCK)
    JOIN [ordering].[SellerOrders] so WITH (UPDLOCK) ON so.[Id] = oi.[SellerOrderId]
    WHERE oi.[OrderId] = @OrderId
      AND oi.[Status] NOT IN (8, 9, 10)
      AND (@SellerOrderId IS NULL OR oi.[SellerOrderId] = @SellerOrderId)
      AND (NOT EXISTS (SELECT 1 FROM @OrderItemIds) OR oi.[Id] IN (SELECT [Id] FROM @OrderItemIds));

    IF EXISTS (SELECT 1 FROM @OrderItemIds i WHERE NOT EXISTS (SELECT 1 FROM @Targets t WHERE t.[OrderItemId] = i.[Id]))
        THROW 57409, N'Ordering.ItemNotCancellable|One of the items cannot be cancelled (it is already cancelled or not in this order).', 1;

    IF NOT EXISTS (SELECT 1 FROM @Targets)
        THROW 57409, N'Ordering.NothingToCancel|There is nothing left to cancel in this order.', 1;

    IF EXISTS (SELECT 1 FROM @Targets t
               WHERE NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedStatuses, ',') s
                                 WHERE TRY_CAST(LTRIM(RTRIM(s.[value])) AS TINYINT) = t.[SoStatus]))
        THROW 57409, N'Ordering.TooLateToCancel|This item has already been packed or shipped and can no longer be cancelled. You can return it after delivery.', 1;

    INSERT INTO [ordering].[Cancellations]
        ([RequestId], [OrderId], [SellerOrderId], [OrderItemId], [Qty], [Amount], [RequestedBy], [ReasonCode], [Reason], [ByUserId], [At])
    SELECT @RequestId, @OrderId, t.[SellerOrderId], t.[OrderItemId], t.[Qty], t.[LineTotal], @RequestedBy, @ReasonCode, @Reason, @ByUserId, @Now
    FROM @Targets t;

    UPDATE oi
    SET [Status] = 8, [CancelledAt] = @Now, [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    JOIN @Targets t ON t.[OrderItemId] = oi.[Id];

    DECLARE @Closed TABLE ([SellerOrderId] BIGINT PRIMARY KEY, [FromStatus] TINYINT, [ShippingFee] DECIMAL (12, 2));

    UPDATE so
    SET [Status] = 8, [CancelledAt] = @Now, [UpdatedAt] = @Now
    OUTPUT inserted.[Id], deleted.[Status], inserted.[ShippingFee] INTO @Closed ([SellerOrderId], [FromStatus], [ShippingFee])
    FROM [ordering].[SellerOrders] so
    WHERE so.[Id] IN (SELECT [SellerOrderId] FROM @Targets)
      AND so.[Status] <> 8
      AND NOT EXISTS (SELECT 1 FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id] AND oi.[Status] <> 8);

    DECLARE @By NVARCHAR (40) = CHOOSE(@RequestedBy, N'the buyer', N'the seller', N'VIENTO', N'VIENTO (not accepted in time)');
    DECLARE @Why NVARCHAR (520) = CASE WHEN NULLIF(LTRIM(RTRIM(@Reason)), N'') IS NULL THEN N'' ELSE N': ' + @Reason END;

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    SELECT @OrderId, c.[SellerOrderId], c.[FromStatus], 8, LEFT(N'Cancelled by ' + @By + @Why, 500), @ByUserId, @Now
    FROM @Closed c;

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [OrderItemId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    SELECT @OrderId, t.[SellerOrderId], t.[OrderItemId], t.[ItemStatus], 8, LEFT(N'Item cancelled by ' + @By + N': ' + t.[ProductName] + @Why, 500), @ByUserId, @Now
    FROM @Targets t
    WHERE t.[SellerOrderId] NOT IN (SELECT [SellerOrderId] FROM @Closed);

    EXEC [ordering].[usp_Order_RefreshStatus] @OrderId = @OrderId;

    COMMIT;

    SELECT @RequestId AS [RequestId], @OrderId AS [OrderId], @OrderNumber AS [OrderNumber], @Owner AS [UserId],
           @PaymentMethod AS [PaymentMethod], @PaymentStatus AS [PaymentStatus], o.[Status] AS [OrderStatus],
           CASE WHEN @PaymentStatus IN (2, 4)
                THEN (SELECT SUM([LineTotal]) FROM @Targets) + ISNULL((SELECT SUM([ShippingFee]) FROM @Closed), 0)
                ELSE 0 END AS [RefundableAmount]
    FROM [ordering].[Orders] o
    WHERE o.[Id] = @OrderId;

    SELECT t.[OrderItemId], t.[SellerOrderId], t.[VariantId], t.[Qty], t.[LineTotal], t.[ProductName]
    FROM @Targets t
    ORDER BY t.[OrderItemId];

    SELECT c.[SellerOrderId], so.[SellerId], so.[SubOrderNumber], c.[FromStatus], c.[ShippingFee]
    FROM @Closed c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    ORDER BY c.[SellerOrderId];
END
GO
