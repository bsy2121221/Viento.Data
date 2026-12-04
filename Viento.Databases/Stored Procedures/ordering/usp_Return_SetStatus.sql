-- Moves a return request to a new status (seller/admin decisions, pickup and receipt, buyer cancellation).
-- @AllowedFrom lists the statuses the move is allowed from; the API decides the rules per action. @UserId (buyer) or
-- @SellerId restricts the call to that owner. Moving to the status it already has does nothing (Changed = 0).
-- Rejected (3) or Cancelled (8) gives the quantity back to the lines. Afterwards each line of the return is set to
-- ReturnRequested (9) while any open return holds it, Returned (10) once its whole quantity has been refunded, or
-- back to Delivered (7).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_SetStatus]
    @ReturnId    BIGINT,
    @AllowedFrom VARCHAR (40),
    @ToStatus    TINYINT,
    @Note        NVARCHAR (500) = NULL,
    @UserId      BIGINT         = NULL,
    @SellerId    BIGINT         = NULL,
    @ByUserId    BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @OrderId BIGINT, @SellerOrderId BIGINT, @Number VARCHAR (24);

    IF @ToStatus NOT BETWEEN 2 AND 10
        THROW 57400, N'Ordering.InvalidReturnStatus|Unsupported return status.', 1;

    BEGIN TRAN;

    SELECT @From = [Status], @OrderId = [OrderId], @SellerOrderId = [SellerOrderId], @Number = [ReturnNumber]
    FROM [ordering].[ReturnRequests] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReturnId
      AND (@UserId IS NULL OR [UserId] = @UserId)
      AND (@SellerId IS NULL OR [SellerId] = @SellerId);

    IF @From IS NULL
        THROW 57404, N'Ordering.ReturnNotFound|Return request not found.', 1;

    IF @From = @ToStatus
    BEGIN
        COMMIT;
        SELECT @ReturnId AS [ReturnId], @From AS [FromStatus], @ToStatus AS [ToStatus], CAST(0 AS BIT) AS [Changed];
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@AllowedFrom, ',') WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) = @From)
    BEGIN
        DECLARE @Message NVARCHAR (400) = N'Ordering.InvalidReturnStatus|This return is '
            + CHOOSE(@From, N'waiting for approval', N'approved', N'rejected', N'waiting for pickup', N'picked up', N'received',
                     N'refunded', N'cancelled', N'replacement shipped', N'completed')
            + N', so this step is not possible now.';
        THROW 57409, @Message, 1;
    END

    UPDATE [ordering].[ReturnRequests]
    SET [Status] = @ToStatus,
        [SellerNote] = CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NOT NULL AND @ToStatus IN (2, 3, 6) THEN @Note ELSE [SellerNote] END,
        [ApprovedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [ApprovedAt] END,
        [PickedUpAt] = CASE WHEN @ToStatus = 5 THEN @Now ELSE [PickedUpAt] END,
        [ReceivedAt] = CASE WHEN @ToStatus = 6 THEN @Now ELSE [ReceivedAt] END,
        [ClosedAt] = CASE WHEN @ToStatus IN (3, 7, 8, 10) THEN @Now ELSE [ClosedAt] END,
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    WHERE [Id] = @ReturnId;

    IF @ToStatus IN (3, 8)
        UPDATE oi
        SET [ReturnedQty] = CASE WHEN oi.[ReturnedQty] >= ri.[Qty] THEN oi.[ReturnedQty] - ri.[Qty] ELSE 0 END
        FROM [ordering].[OrderItems] oi
        JOIN [ordering].[ReturnItems] ri ON ri.[OrderItemId] = oi.[Id]
        WHERE ri.[ReturnRequestId] = @ReturnId;

    UPDATE oi
    SET [Status] = CASE
            WHEN EXISTS (SELECT 1 FROM [ordering].[ReturnItems] ri2
                         JOIN [ordering].[ReturnRequests] rr2 ON rr2.[Id] = ri2.[ReturnRequestId]
                         WHERE ri2.[OrderItemId] = oi.[Id] AND rr2.[Type] = 2 AND rr2.[Status] IN (1, 2, 4, 5, 6, 9)) THEN 9
            WHEN EXISTS (SELECT 1 FROM [ordering].[ReturnItems] ri2
                         JOIN [ordering].[ReturnRequests] rr2 ON rr2.[Id] = ri2.[ReturnRequestId]
                         WHERE ri2.[OrderItemId] = oi.[Id] AND rr2.[Type] = 1 AND rr2.[Status] IN (1, 2, 4, 5, 6)) THEN 9
            WHEN ISNULL((SELECT SUM(ri3.[Qty]) FROM [ordering].[ReturnItems] ri3
                         JOIN [ordering].[ReturnRequests] rr3 ON rr3.[Id] = ri3.[ReturnRequestId]
                         WHERE ri3.[OrderItemId] = oi.[Id] AND rr3.[Type] = 1 AND rr3.[Status] = 7), 0) >= oi.[Qty] THEN 10
            ELSE 7 END,
        [UpdatedAt] = @Now
    FROM [ordering].[OrderItems] oi
    WHERE oi.[Id] IN (SELECT [OrderItemId] FROM [ordering].[ReturnItems] WHERE [ReturnRequestId] = @ReturnId);

    INSERT INTO [ordering].[OrderStatusHistory] ([OrderId], [SellerOrderId], [FromStatus], [ToStatus], [Note], [ByUserId], [At])
    VALUES (@OrderId, @SellerOrderId, 9, CASE WHEN @ToStatus = 7 THEN 10 ELSE 9 END,
            LEFT(N'Return ' + @Number + N': '
                 + CHOOSE(@ToStatus, N'', N'approved', N'rejected', N'pickup scheduled', N'picked up', N'received by the seller',
                          N'refund issued', N'cancelled by the buyer', N'replacement shipped', N'completed')
                 + CASE WHEN NULLIF(LTRIM(RTRIM(@Note)), N'') IS NULL THEN N'' ELSE N' (' + @Note + N')' END, 500),
            @ByUserId, @Now);

    COMMIT;

    SELECT @ReturnId AS [ReturnId], @From AS [FromStatus], @ToStatus AS [ToStatus], CAST(1 AS BIT) AS [Changed];
END
GO
