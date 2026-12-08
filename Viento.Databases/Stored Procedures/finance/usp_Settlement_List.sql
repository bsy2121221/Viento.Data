-- Paged settlements. @SellerId: one seller (seller panel) or a filter for admins. @Status: 1 Pending, 2 Paid,
-- 3 Cancelled. @From / @To (UTC, @To exclusive) filter CreatedAt. @Search matches the settlement number, UTR,
-- seller code or store name. Sort: createdAt (default), netAmount, paidAt.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_List]
    @SellerId   BIGINT        = NULL,
    @Status     TINYINT       = NULL,
    @From       DATETIME2 (3) = NULL,
    @To         DATETIME2 (3) = NULL,
    @Search     NVARCHAR (60) = NULL,
    @PageNumber INT           = 1,
    @PageSize   INT           = 20,
    @SortBy     VARCHAR (20)  = NULL,
    @SortDir    VARCHAR (4)   = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (70) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankAccountLast4],
           st.[BankIfsc], st.[UtrNumber], st.[PaidAt], st.[CreatedAt]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND (@Status IS NULL OR st.[Status] = @Status)
      AND (@From IS NULL OR st.[CreatedAt] >= @From)
      AND (@To IS NULL OR st.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR st.[SettlementNumber] LIKE @Pattern OR st.[UtrNumber] LIKE @Pattern
           OR s.[SellerCode] LIKE @Pattern OR s.[StoreName] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'netAmount' AND @Desc = 0 THEN st.[NetAmount] END ASC,
        CASE WHEN @SortBy = 'netAmount' AND @Desc = 1 THEN st.[NetAmount] END DESC,
        CASE WHEN @SortBy = 'paidAt' AND @Desc = 0 THEN st.[PaidAt] END ASC,
        CASE WHEN @SortBy = 'paidAt' AND @Desc = 1 THEN st.[PaidAt] END DESC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('netAmount', 'paidAt') AND @Desc = 0 THEN st.[Id] END ASC,
        CASE WHEN ISNULL(@SortBy, '') NOT IN ('netAmount', 'paidAt') AND @Desc = 1 THEN st.[Id] END DESC,
        st.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND (@Status IS NULL OR st.[Status] = @Status)
      AND (@From IS NULL OR st.[CreatedAt] >= @From)
      AND (@To IS NULL OR st.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR st.[SettlementNumber] LIKE @Pattern OR st.[UtrNumber] LIKE @Pattern
           OR s.[SellerCode] LIKE @Pattern OR s.[StoreName] LIKE @Pattern);
END
GO
