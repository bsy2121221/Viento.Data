-- A buyer's return or exchange request for delivered lines of one seller order, in one transaction.
-- Checks: the buyer owns the order, the seller order is delivered, each line allows returns, the return window
-- (DeliveredAt + the line's ReturnPolicyDays) is still open and the quantity has not been returned already.
-- Refund per line = its line total for the returned quantity (proportional; the last unit gets the remainder, so the
-- refunds of one line never add up to more than it cost). Exchanges refund nothing.
-- The lines move to ReturnRequested (9) and ReturnedQty goes up. The pickup address is the order's delivery address.
-- Result: ReturnId, ReturnNumber, RefundAmount.
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_Create]
    @SellerOrderId BIGINT,
    @UserId        BIGINT,
    @Type          TINYINT,
    @ReasonCode    VARCHAR (30),
    @Comment       NVARCHAR (1000)             = NULL,
    @RefundMethod  TINYINT                     = NULL,
    @BankHolderName       NVARCHAR (150)       = NULL,
    @BankAccountEncrypted VARCHAR (1000)       = NULL,
    @BankAccountLast4     CHAR (4)             = NULL,
    @BankIfsc             CHAR (11)            = NULL,
    @Items         [ordering].[ReturnItemTvp] READONLY,
    @Images        [ordering].[ReturnImageTvp] READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @OrderId BIGINT, @SellerId BIGINT, @Status TINYINT, @DeliveredAt DATETIME2 (3), @Sub VARCHAR (20), @Owner BIGINT;

    IF @Type NOT IN (1, 2) OR (@Type = 1 AND ISNULL(@RefundMethod, 0) NOT IN (1, 2))
        THROW 57400, N'Ordering.InvalidReturn|Choose return or exchange, and how you want the refund.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Items)
        THROW 57400, N'Ordering.InvalidReturn|Choose at least one item to return.', 1;
    IF @Type = 1 AND @RefundMethod = 2 AND (@BankAccountEncrypted IS NULL OR @BankIfsc IS NULL OR @BankHolderName IS NULL)
        THROW 57400, N'Ordering.BankDetailsRequired|Enter the bank account for the refund.', 1;
    IF @Type = 2 AND EXISTS (SELECT 1 FROM @Items WHERE [ExchangeVariantId] IS NULL)
        THROW 57400, N'Ordering.InvalidReturn|Choose the replacement for each item.', 1;

    BEGIN TRAN;

    SELECT @OrderId = so.[OrderId], @SellerId = so.[SellerId], @Status = so.[Status], @DeliveredAt = so.[DeliveredAt],
           @Sub = so.[SubOrderNumber], @Owner = o.[UserId]
    FROM [ordering].[SellerOrders] so WITH (UPDLOCK, HOLDLOCK)
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    WHERE so.[Id] = @SellerOrderId;

    IF @Owner IS NULL OR @Owner <> @UserId
        THROW 57404, N'Ordering.OrderNotFound|Order not found.', 1;
    IF @Status <> 7 OR @DeliveredAt IS NULL
        THROW 57409, N'Ordering.NotDelivered|Items can be returned only after they are delivered.', 1;

    DECLARE @Lines TABLE
    (
        [OrderItemId]         BIGINT PRIMARY KEY,
        [Qty]                 INT,
        [LineQty]             INT,
        [ReturnedQty]         INT,
        [LineTotal]           DECIMAL (12, 2),
        [Allocated]           DECIMAL (12, 2),
        [ReturnPolicyDays]    TINYINT,
        [ItemStatus]          TINYINT,
        [ExchangeVariantId]   BIGINT,
        [ExchangeVariantText] NVARCHAR (120)
    );

    INSERT INTO @Lines
    SELECT i.[OrderItemId], i.[Qty], oi.[Qty], oi.[ReturnedQty], oi.[LineTotal],
           ISNULL((SELECT SUM(ri.[RefundAmount]) FROM [ordering].[ReturnItems] ri
                   JOIN [ordering].[ReturnRequests] rr ON rr.[Id] = ri.[ReturnRequestId]
                   WHERE ri.[OrderItemId] = oi.[Id] AND rr.[Status] NOT IN (3, 8)), 0),
           oi.[ReturnPolicyDays], oi.[Status], i.[ExchangeVariantId], i.[ExchangeVariantText]
    FROM @Items i
    JOIN [ordering].[OrderItems] oi WITH (UPDLOCK) ON oi.[Id] = i.[OrderItemId] AND oi.[SellerOrderId] = @SellerOrderId;

    IF (SELECT COUNT(*) FROM @Lines) <> (SELECT COUNT(*) FROM @Items)
       OR EXISTS (SELECT 1 FROM @Lines WHERE [ItemStatus] = 8 OR [Qty] <= 0 OR [Qty] > [LineQty] - [ReturnedQty])
        THROW 57409, N'Ordering.ItemNotReturnable|One of the items cannot be returned (already returned, cancelled, or not in this order).', 1;
    IF EXISTS (SELECT 1 FROM @Lines WHERE [ReturnPolicyDays] = 0)
        THROW 57409, N'Ordering.NoReturns|One of the items is not returnable.', 1;
    IF EXISTS (SELECT 1 FROM @Lines WHERE DATEADD(DAY, [ReturnPolicyDays], @DeliveredAt) < @Now)
        THROW 57409, N'Ordering.ReturnWindowClosed|The return window for one of the items has closed.', 1;

    DECLARE @N INT = (SELECT COUNT(*) FROM [ordering].[ReturnRequests] WHERE [SellerOrderId] = @SellerOrderId) + 1;
    DECLARE @ReturnNumber VARCHAR (24) = 'R' + @Sub + '-' + CAST(@N AS VARCHAR (5));

    INSERT INTO [ordering].[ReturnRequests]
        ([ReturnNumber], [OrderId], [SellerOrderId], [SellerId], [UserId], [Type], [ReasonCode], [Comment], [Status], [RefundMethod],
         [RefundAmount], [BankHolderName], [BankAccountEncrypted], [BankAccountLast4], [BankIfsc], [ContactName], [ContactMobile], [Line1], [Line2], [Landmark], [City], [StateName], [StateCode], [Pincode], [RequestedAt])
    SELECT @ReturnNumber, @OrderId, @SellerOrderId, @SellerId, @UserId, @Type, @ReasonCode, NULLIF(LTRIM(RTRIM(@Comment)), N''), 1,
           CASE WHEN @Type = 1 THEN @RefundMethod END, 0,
           CASE WHEN @RefundMethod = 2 THEN @BankHolderName END, CASE WHEN @RefundMethod = 2 THEN @BankAccountEncrypted END,
           CASE WHEN @RefundMethod = 2 THEN @BankAccountLast4 END, CASE WHEN @RefundMethod = 2 THEN @BankIfsc END, a.[ContactName], a.[ContactMobile], a.[Line1], a.[Line2], a.[Landmark], a.[City],
           a.[StateName], a.[StateCode], a.[Pincode], @Now
    FROM [ordering].[OrderAddresses] a
    WHERE a.[OrderId] = @OrderId AND a.[Type] = 1;

    DECLARE @ReturnId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [ordering].[ReturnItems] ([ReturnRequestId], [OrderItemId], [Qty], [RefundAmount], [ExchangeVariantId], [ExchangeVariantText])
    SELECT @ReturnId, l.[OrderItemId], l.[Qty],
           CASE WHEN @Type = 2 THEN 0
                WHEN l.[ReturnedQty] + l.[Qty] = l.[LineQty] THEN l.[LineTotal] - l.[Allocated]
                ELSE ROUND(l.[LineTotal] * l.[Qty] / l.[LineQty], 2) END,
           CASE WHEN @Type = 2 THEN l.[ExchangeVariantId] END,
           CASE WHEN @Type = 2 THEN l.[ExchangeVariantText] END
    FROM @Lines l;

    UPDATE [ordering].[ReturnRequests]
    SET [RefundAmount] = (SELECT SUM([RefundAmount]) FROM [ordering].[ReturnItems] WHERE [ReturnRequestId] = @ReturnId)
    WHERE [Id] = @ReturnId;

    INSERT INTO [ordering].[ReturnImages] ([ReturnRequestId], [FileKey], [ContentType], [SortOrder])
    SELECT @ReturnId, [FileKey], [ContentType], [SortOrder] FROM @Images;

    UPDATE oi
    SET [ReturnedQty] = oi.[ReturnedQty] + l.[Qty], [Status] = 9, [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    JOIN @Lines l ON l.[OrderItemId] = oi.[Id];

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, 7, 9, CASE WHEN @Type = 1 THEN N'Return requested: ' ELSE N'Exchange requested: ' END + @ReturnNumber, @UserId, @Now);

    COMMIT;

    SELECT rr.[Id] AS [ReturnId], rr.[ReturnNumber], rr.[RefundAmount]
    FROM [ordering].[ReturnRequests] rr
    WHERE rr.[Id] = @ReturnId;
END
GO
