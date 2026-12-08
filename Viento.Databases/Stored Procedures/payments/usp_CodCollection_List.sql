-- Cash collected by couriers on cash-on-delivery parcels. @Remitted: 0 = still with the courier, 1 = remitted,
-- NULL = all. @From / @To (UTC, @To exclusive) filter CollectedAt. @Search matches the order / sub-order number or the
-- remittance reference. Result 3: totals for the filter.
-- Reads ordering.SellerOrders / Orders and shipping.Shipments for the numbers and courier (display read, see README).
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_List]
    @Remitted   BIT           = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (60) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 50,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (70) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT c.[Id], c.[SellerOrderId], c.[OrderId], o.[OrderNumber], so.[SubOrderNumber], c.[Amount], c.[CollectedAt], c.[RemittedAt],
           c.[RemittanceRef], sh.[CourierName], sh.[Awb]
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    OUTER APPLY (SELECT TOP (1) s.[CourierName], s.[Awb] FROM [shipping].[Shipments] s
                 WHERE s.[SellerOrderId] = c.[SellerOrderId] AND s.[Direction] = 1 ORDER BY s.[Id] DESC) sh
    WHERE (@Remitted IS NULL OR (@Remitted = 1 AND c.[RemittedAt] IS NOT NULL) OR (@Remitted = 0 AND c.[RemittedAt] IS NULL))
      AND (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern OR c.[RemittanceRef] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN c.[CollectedAt] END ASC,
        CASE WHEN @Asc = 0 THEN c.[CollectedAt] END DESC,
        c.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [payments].[CodCollections] c
    JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
    JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
    WHERE (@Remitted IS NULL OR (@Remitted = 1 AND c.[RemittedAt] IS NOT NULL) OR (@Remitted = 0 AND c.[RemittedAt] IS NULL))
      AND (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To)
      AND (@Pattern IS NULL OR o.[OrderNumber] LIKE @Pattern OR so.[SubOrderNumber] LIKE @Pattern OR c.[RemittanceRef] LIKE @Pattern);

    SELECT ISNULL(SUM(c.[Amount]), 0) AS [Collected],
           ISNULL(SUM(CASE WHEN c.[RemittedAt] IS NOT NULL THEN c.[Amount] END), 0) AS [Remitted],
           ISNULL(SUM(CASE WHEN c.[RemittedAt] IS NULL THEN c.[Amount] END), 0) AS [Outstanding],
           COUNT(CASE WHEN c.[RemittedAt] IS NULL THEN 1 END) AS [OutstandingCount]
    FROM [payments].[CodCollections] c
    WHERE (@From IS NULL OR c.[CollectedAt] >= @From)
      AND (@To IS NULL OR c.[CollectedAt] < @To);
END
GO
