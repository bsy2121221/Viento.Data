-- Ledger entries, newest first, with the seller's running balance (the balance after each entry).
-- @SellerId: one seller (seller statement / admin seller view); NULL = all sellers.
-- @EntryType filters one type. @Settled: 1 = in a settlement, 0 = not settled yet, NULL = all.
-- @From / @To (UTC, @To exclusive) filter CreatedAt. @Search matches the order, sub-order or settlement number.
-- Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Ledger_List]
    @SellerId   BIGINT         = NULL,
    @EntryType  TINYINT        = NULL,
    @Settled    BIT            = NULL,
    @From       DATETIME2 (3)  = NULL,
    @To         DATETIME2 (3)  = NULL,
    @Search     NVARCHAR (40)  = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 50,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (50) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                          ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    ;WITH l AS
    (
        SELECT e.[Id], e.[SellerId], e.[EntryType], e.[Amount], e.[Description], e.[RefType], e.[RefId], e.[SellerOrderId],
               e.[OrderNumber], e.[SubOrderNumber], e.[AvailableOn], e.[SettlementId], e.[CreatedAt],
               SUM(e.[Amount]) OVER (PARTITION BY e.[SellerId] ORDER BY e.[Id] ROWS UNBOUNDED PRECEDING) AS [Balance]
        FROM [finance].[SellerLedger] e
        WHERE (@SellerId IS NULL OR e.[SellerId] = @SellerId)
    )
    SELECT l.[Id], l.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], l.[EntryType], l.[Amount], l.[Balance],
           l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId], l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn],
           l.[SettlementId], st.[SettlementNumber], st.[Status] AS [SettlementStatus], l.[CreatedAt]
    FROM l
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE (@EntryType IS NULL OR l.[EntryType] = @EntryType)
      AND (@Settled IS NULL OR (@Settled = 1 AND l.[SettlementId] IS NOT NULL) OR (@Settled = 0 AND l.[SettlementId] IS NULL))
      AND (@From IS NULL OR l.[CreatedAt] >= @From)
      AND (@To IS NULL OR l.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR l.[OrderNumber] LIKE @Pattern OR l.[SubOrderNumber] LIKE @Pattern OR st.[SettlementNumber] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN l.[Id] END ASC,
        CASE WHEN @Asc = 0 THEN l.[Id] END DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [finance].[SellerLedger] l
    LEFT JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE (@SellerId IS NULL OR l.[SellerId] = @SellerId)
      AND (@EntryType IS NULL OR l.[EntryType] = @EntryType)
      AND (@Settled IS NULL OR (@Settled = 1 AND l.[SettlementId] IS NOT NULL) OR (@Settled = 0 AND l.[SettlementId] IS NULL))
      AND (@From IS NULL OR l.[CreatedAt] >= @From)
      AND (@To IS NULL OR l.[CreatedAt] < @To)
      AND (@Pattern IS NULL OR l.[OrderNumber] LIKE @Pattern OR l.[SubOrderNumber] LIKE @Pattern OR st.[SettlementNumber] LIKE @Pattern);
END
GO
