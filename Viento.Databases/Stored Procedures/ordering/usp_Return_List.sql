-- Paged return requests, newest first. Buyer: @UserId. Seller: @SellerId. Admin: neither.
-- @Statuses: comma-separated list (e.g. '1' waiting for approval, '2,4,5' in progress). @Search matches the return,
-- order or sub-order number, or the buyer's name/mobile.
-- Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [ordering].[usp_Return_List]
    @UserId     BIGINT         = NULL,
    @SellerId   BIGINT         = NULL,
    @Statuses   VARCHAR (40)   = NULL,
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
    DECLARE @StatusList TABLE ([Status] TINYINT PRIMARY KEY);
    INSERT INTO @StatusList ([Status])
    SELECT DISTINCT TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT)
    FROM STRING_SPLIT(NULLIF(LTRIM(RTRIM(@Statuses)), ''), ',')
    WHERE TRY_CAST(LTRIM(RTRIM([value])) AS TINYINT) IS NOT NULL;
    DECLARE @AnyStatus BIT = CASE WHEN EXISTS (SELECT 1 FROM @StatusList) THEN 0 ELSE 1 END;

    SELECT rr.[Id], rr.[ReturnNumber], o.[OrderNumber], so.[SubOrderNumber], rr.[SellerId], s.[StoreName] AS [SellerName],
           o.[BuyerName], o.[BuyerMobile], o.[PaymentMethod], rr.[Type], rr.[ReasonCode], rr.[Status], rr.[RefundMethod],
           rr.[RefundAmount], rr.[RequestedAt], rr.[ClosedAt], rr.[City], rr.[Pincode],
           (SELECT SUM(ri.[Qty]) FROM [ordering].[ReturnItems] ri WHERE ri.[ReturnRequestId] = rr.[Id]) AS [ItemCount],
           fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    JOIN [sellers].[Sellers] s ON s.[Id] = rr.[SellerId]
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl]
                 FROM [ordering].[ReturnItems] ri JOIN [ordering].[OrderItems] oi ON oi.[Id] = ri.[OrderItemId]
                 WHERE ri.[ReturnRequestId] = rr.[Id] ORDER BY ri.[Id]) fi
    WHERE (@UserId IS NULL OR rr.[UserId] = @UserId)
      AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
      AND (@AnyStatus = 1 OR rr.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR rr.[ReturnNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern
           OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'refundAmount' AND @Desc = 0 THEN rr.[RefundAmount] END ASC,
        CASE WHEN @SortBy = 'refundAmount' AND @Desc = 1 THEN rr.[RefundAmount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'requestedAt') <> 'refundAmount' AND @Desc = 0 THEN rr.[RequestedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'requestedAt') <> 'refundAmount' AND @Desc = 1 THEN rr.[RequestedAt] END DESC,
        rr.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[ReturnRequests] rr
    JOIN [ordering].[Orders] o ON o.[Id] = rr.[OrderId]
    JOIN [ordering].[SellerOrders] so ON so.[Id] = rr.[SellerOrderId]
    WHERE (@UserId IS NULL OR rr.[UserId] = @UserId)
      AND (@SellerId IS NULL OR rr.[SellerId] = @SellerId)
      AND (@AnyStatus = 1 OR rr.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Pattern IS NULL OR rr.[ReturnNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern
           OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern);
END
GO
