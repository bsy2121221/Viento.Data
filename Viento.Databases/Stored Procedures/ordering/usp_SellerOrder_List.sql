-- A seller's orders (their part of each order), newest first. @Search matches the order or sub-order number.
-- Only the buyer's city and PIN code are returned in the list (the full address is on the order page).
CREATE OR ALTER PROCEDURE [ordering].[usp_SellerOrder_List]
    @SellerId   BIGINT,
    @Status     TINYINT        = NULL,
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

    SELECT so.[Id] AS [SellerOrderId], so.[SubOrderNumber], o.[OrderNumber], so.[Status], so.[ItemCount], so.[ItemsTotal],
           so.[DiscountTotal], so.[ShippingFee], so.[Total], o.[PaymentMethod], o.[PaymentStatus], o.[PlacedAt],
           a.[City] AS [ShipCity], a.[Pincode] AS [ShipPincode], fi.[ProductName] AS [FirstItemName], fi.[ImageUrl] AS [FirstItemImageUrl],
           (SELECT COUNT(*) FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id]) AS [LineCount]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    LEFT JOIN [ordering].[OrderAddresses] a ON a.[OrderId] = o.[Id] AND a.[Type] = 1
    OUTER APPLY (SELECT TOP (1) oi.[ProductName], oi.[ImageUrl] FROM [ordering].[OrderItems] oi WHERE oi.[SellerOrderId] = so.[Id] ORDER BY oi.[Id]) fi
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'total' AND @Desc = 0 THEN so.[Total] END ASC,
        CASE WHEN @SortBy = 'total' AND @Desc = 1 THEN so.[Total] END DESC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 0 THEN so.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'placedAt') <> 'total' AND @Desc = 1 THEN so.[CreatedAt] END DESC,
        so.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [ordering].[SellerOrders] so
    JOIN [ordering].[Orders] o ON o.[Id] = so.[OrderId]
    WHERE so.[SellerId] = @SellerId
      AND (@Status IS NULL OR so.[Status] = @Status)
      AND (@Pattern IS NULL OR so.[SubOrderNumber] LIKE @Pattern OR o.[OrderNumber] LIKE @Pattern);
END
GO
