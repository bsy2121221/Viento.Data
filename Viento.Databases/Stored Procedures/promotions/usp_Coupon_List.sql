-- Paged coupon list for the admin (@SellerId NULL: all; a value: that seller's coupons) and for a seller (own coupons).
-- @State: NULL = all, 'live' (active and running now), 'scheduled', 'expired', 'inactive'.
-- Sort: code, startsAt, endsAt, usedCount, createdAt (default). Reads sellers.Sellers for the store name (display).
CREATE OR ALTER PROCEDURE [promotions].[usp_Coupon_List]
    @SellerId   BIGINT         = NULL,
    @Search     NVARCHAR (100) = NULL,
    @State      VARCHAR (10)   = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;

    SELECT c.[Id], c.[Code], c.[Title], c.[Description], c.[Type], c.[Value], c.[MaxDiscount], c.[MinOrderValue], c.[StartsAt],
           c.[EndsAt], c.[TotalLimit], c.[PerUserLimit], c.[UsedCount], c.[FundedBy], c.[SellerId], s.[StoreName] AS [SellerName],
           c.[IsPublic], c.[IsActive], c.[CreatedAt], c.[UpdatedAt], c.[RowVer],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [promotions].[CouponCategories] x WHERE x.[CouponId] = c.[Id])
                       OR EXISTS (SELECT 1 FROM [promotions].[CouponProducts] x WHERE x.[CouponId] = c.[Id])
                       OR EXISTS (SELECT 1 FROM [promotions].[CouponSellers] x WHERE x.[CouponId] = c.[Id])
                     THEN 1 ELSE 0 END AS BIT) AS [HasScope]
    FROM [promotions].[Coupons] c
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = c.[SellerId]
    WHERE (@SellerId IS NULL OR c.[SellerId] = @SellerId)
      AND (@Pattern IS NULL OR c.[Code] LIKE @Pattern OR c.[Title] LIKE @Pattern)
      AND (@State IS NULL
           OR (@State = 'live' AND c.[IsActive] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
               AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit]))
           OR (@State = 'scheduled' AND c.[IsActive] = 1 AND c.[StartsAt] > @Now)
           OR (@State = 'expired' AND ((c.[EndsAt] IS NOT NULL AND c.[EndsAt] <= @Now) OR (c.[TotalLimit] IS NOT NULL AND c.[UsedCount] >= c.[TotalLimit])))
           OR (@State = 'inactive' AND c.[IsActive] = 0))
    ORDER BY
        CASE WHEN @SortBy = 'code' AND @Desc = 0 THEN c.[Code] END ASC,
        CASE WHEN @SortBy = 'code' AND @Desc = 1 THEN c.[Code] END DESC,
        CASE WHEN @SortBy = 'startsAt' AND @Desc = 0 THEN c.[StartsAt] END ASC,
        CASE WHEN @SortBy = 'startsAt' AND @Desc = 1 THEN c.[StartsAt] END DESC,
        CASE WHEN @SortBy = 'endsAt' AND @Desc = 0 THEN c.[EndsAt] END ASC,
        CASE WHEN @SortBy = 'endsAt' AND @Desc = 1 THEN c.[EndsAt] END DESC,
        CASE WHEN @SortBy = 'usedCount' AND @Desc = 0 THEN c.[UsedCount] END ASC,
        CASE WHEN @SortBy = 'usedCount' AND @Desc = 1 THEN c.[UsedCount] END DESC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') NOT IN ('code', 'startsAt', 'endsAt', 'usedCount') AND @Desc = 0 THEN c.[CreatedAt] END ASC,
        CASE WHEN ISNULL(@SortBy, 'createdAt') NOT IN ('code', 'startsAt', 'endsAt', 'usedCount') AND @Desc = 1 THEN c.[CreatedAt] END DESC,
        c.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [promotions].[Coupons] c
    WHERE (@SellerId IS NULL OR c.[SellerId] = @SellerId)
      AND (@Pattern IS NULL OR c.[Code] LIKE @Pattern OR c.[Title] LIKE @Pattern)
      AND (@State IS NULL
           OR (@State = 'live' AND c.[IsActive] = 1 AND c.[StartsAt] <= @Now AND (c.[EndsAt] IS NULL OR c.[EndsAt] > @Now)
               AND (c.[TotalLimit] IS NULL OR c.[UsedCount] < c.[TotalLimit]))
           OR (@State = 'scheduled' AND c.[IsActive] = 1 AND c.[StartsAt] > @Now)
           OR (@State = 'expired' AND ((c.[EndsAt] IS NOT NULL AND c.[EndsAt] <= @Now) OR (c.[TotalLimit] IS NOT NULL AND c.[UsedCount] >= c.[TotalLimit])))
           OR (@State = 'inactive' AND c.[IsActive] = 0));
END
GO
