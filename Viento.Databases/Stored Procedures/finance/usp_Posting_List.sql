-- Posted seller orders (the per-order breakdown of sale, refund, commission, GST on commission, TCS and net).
-- @SellerId: one seller; @From / @To (UTC, @To exclusive) filter PostedAt; @Search matches the order / sub-order number.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Posting_List]
    @SellerId   BIGINT        = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (40) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 50,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (50) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT p.[SellerOrderId], p.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], p.[OrderNumber], p.[SubOrderNumber],
           p.[PlacedAt], p.[DeliveredAt], p.[ReturnWindowEndAt], p.[SaleAmount], p.[RefundAmount], p.[TaxableValue], p.[Commission],
           p.[CommissionGst], p.[Tcs], p.[TcsPercent], p.[ShippingCredit], p.[NetAmount], p.[Detail], p.[PostedAt]
    FROM [finance].[SellerOrderPostings] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    WHERE (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@From IS NULL OR p.[PostedAt] >= @From)
      AND (@To IS NULL OR p.[PostedAt] < @To)
      AND (@Pattern IS NULL OR p.[OrderNumber] LIKE @Pattern OR p.[SubOrderNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN p.[PostedAt] END ASC,
        CASE WHEN @Asc = 0 THEN p.[PostedAt] END DESC,
        p.[SellerOrderId] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[SellerOrderPostings] p
    WHERE (@SellerId IS NULL OR p.[SellerId] = @SellerId)
      AND (@From IS NULL OR p.[PostedAt] >= @From)
      AND (@To IS NULL OR p.[PostedAt] < @To)
      AND (@Pattern IS NULL OR p.[OrderNumber] LIKE @Pattern OR p.[SubOrderNumber] LIKE @Pattern);
END
GO
