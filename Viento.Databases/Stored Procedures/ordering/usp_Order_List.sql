-- Paged orders. Buyer ("My orders"): @UserId set. Admin: @UserId NULL with optional filters.
-- @Search matches the order number, buyer name or mobile. @FromDate/@ToDate filter PlacedAt (UTC, inclusive/exclusive).
-- Sort: placedAt (default), grandTotal, orderNumber.
CREATE OR ALTER PROCEDURE [ordering].[usp_Order_List]
    @UserId        BIGINT         = NULL,
    @Status        TINYINT        = NULL,
    @PaymentStatus TINYINT        = NULL,
    @PaymentMethod TINYINT        = NULL,
    @Search        NVARCHAR (100) = NULL,
    @FromDate      DATETIME2 (3)  = NULL,
    @ToDate        DATETIME2 (3)  = NULL,
    @PageNumber    INT            = 1,
    @PageSize      INT            = 20,
    @SortBy        VARCHAR (20)   = NULL,
    @SortDir       VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT o.[Id], o.[OrderNumber], o.[UserId], o.[Status], o.[PaymentMethod], o.[PaymentStatus], o.[ItemCount], o.[ItemsTotal],
           o.[DiscountTotal], o.[ShippingTotal], o.[CodFee], o.[GrandTotal], o.[CouponCode], o.[BuyerName], o.[BuyerMobile],
           o.[PlacedAt], o.[PaidAt],
           (SELECT COUNT(*) FROM [ordering].[SellerOrders] so WHERE so.[OrderId] = o.[Id]) AS [SellerCount],
           fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl],
           (SELECT COUNT(*) FROM [ordering].[OrderItems] oi WHERE oi.[OrderId] = o.[Id]) AS [LineCount],
           a.[City] AS [ShipCity], a.[Pincode] AS [ShipPincode]
    FROM [ordering].[Orders] o
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl] FROM [ordering].[OrderItems] oi WHERE oi.[OrderId] = o.[Id] ORDER BY oi.[Id]) fi
    LEFT JOIN [ordering].[OrderAddresses] a ON a.[OrderId] = o.[Id] AND a.[Type] = 1
    WHERE (@UserId IS NULL OR o.[UserId] = @UserId)
      AND (@Status IS NULL OR o.[Status] = @Status)
      AND (@PaymentStatus IS NULL OR o.[PaymentStatus] = @PaymentStatus)
      AND (@PaymentMethod IS NULL OR o.[PaymentMethod] = @PaymentMethod)
      AND (@FromDate IS NULL OR o.[PlacedAt] >= @FromDate)
      AND (@ToDate IS NULL OR o.[PlacedAt] < @ToDate)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'grandTotal' AND @Desc = 0 THEN o.[GrandTotal] END ASC,
        CASE WHEN @SortBy = 'grandTotal' AND @Desc = 1 THEN o.[GrandTotal] END DESC,
        CASE WHEN @SortBy = 'orderNumber' AND @Desc = 0 THEN o.[OrderNumber] END ASC,
        CASE WHEN @SortBy = 'orderNumber' AND @Desc = 1 THEN o.[OrderNumber] END DESC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') NOT IN ('grandTotal', 'orderNumber') AND @Desc = 0 THEN o.[PlacedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') NOT IN ('grandTotal', 'orderNumber') AND @Desc = 1 THEN o.[PlacedAt] END DESC,
        o.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[Orders] o
    WHERE (@UserId IS NULL OR o.[UserId] = @UserId)
      AND (@Status IS NULL OR o.[Status] = @Status)
      AND (@PaymentStatus IS NULL OR o.[PaymentStatus] = @PaymentStatus)
      AND (@PaymentMethod IS NULL OR o.[PaymentMethod] = @PaymentMethod)
      AND (@FromDate IS NULL OR o.[PlacedAt] >= @FromDate)
      AND (@ToDate IS NULL OR o.[PlacedAt] < @ToDate)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR o.[BuyerName] LIKE @Pattern OR o.[BuyerMobile] LIKE @Pattern);
END
GO
