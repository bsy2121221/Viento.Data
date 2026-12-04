-- Paged refunds, newest first. Filters: @OrderId (an order's refunds), @UserId (a buyer's), @Status, @Method,
-- @Search (refund or order number, UTR). Bank account numbers are never returned here (last 4 digits only).
CREATE OR ALTER PROCEDURE [payments].[usp_Refund_List]
    @OrderId    BIGINT         = NULL,
    @UserId     BIGINT         = NULL,
    @Status     TINYINT        = NULL,
    @Method     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT r.[Id], r.[RefundNumber], r.[OrderId], r.[OrderNumber], r.[UserId], r.[Gateway], r.[GatewayPaymentId], r.[Method], r.[Amount],
           r.[Reason], r.[RefType], r.[RefId], r.[Status], r.[GatewayRefundId], r.[BankHolderName], r.[BankAccountLast4], r.[BankIfsc],
           r.[UtrNumber], r.[Attempts], r.[LastError], r.[CreatedAt], r.[ProcessedAt], r.[CompletedAt]
    FROM [payments].[Refunds] r
    WHERE (@OrderId IS NULL OR r.[OrderId] = @OrderId)
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@Status IS NULL OR r.[Status] = @Status)
      AND (@Method IS NULL OR r.[Method] = @Method)
      AND (@Pattern IS NULL OR r.[RefundNumber] LIKE @Pattern OR r.[OrderNumber] LIKE @Pattern OR r.[UtrNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'amount' AND @Desc = 0 THEN r.[Amount] END ASC,
        CASE WHEN @SortBy = 'amount' AND @Desc = 1 THEN r.[Amount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') <> 'amount' AND @Desc = 0 THEN r.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') <> 'amount' AND @Desc = 1 THEN r.[CreatedAt] END DESC,
        r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [payments].[Refunds] r
    WHERE (@OrderId IS NULL OR r.[OrderId] = @OrderId)
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@Status IS NULL OR r.[Status] = @Status)
      AND (@Method IS NULL OR r.[Method] = @Method)
      AND (@Pattern IS NULL OR r.[RefundNumber] LIKE @Pattern OR r.[OrderNumber] LIKE @Pattern OR r.[UtrNumber] LIKE @Pattern);
END
GO
