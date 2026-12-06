-- Reviews for the buyer (@UserId), the seller panel (@SellerId) or the admin moderation queue (neither).
-- @Statuses: comma-separated (e.g. '1' pending). @Rating: exact stars. @Search matches the product name, the
-- reviewer name, the title or the text. @SortBy: 'createdAt' (default), 'rating', 'helpful'.
-- Results: 1 reviews of the page, 2 TotalCount, 3 photos of those reviews.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_List]
    @UserId     BIGINT         = NULL,
    @SellerId   BIGINT         = NULL,
    @ProductId  BIGINT         = NULL,
    @Statuses   VARCHAR (20)   = NULL,
    @Rating     TINYINT        = NULL,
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

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT r.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @SortBy = 'rating' AND @Desc = 0 THEN r.[Rating] END ASC,
               CASE WHEN @SortBy = 'rating' AND @Desc = 1 THEN r.[Rating] END DESC,
               CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
               CASE WHEN @Desc = 0 THEN r.[CreatedAt] END ASC,
               CASE WHEN @Desc = 1 THEN r.[CreatedAt] END DESC,
               r.[Id] DESC)
    FROM [reviews].[Reviews] r
    WHERE r.[IsDeleted] = 0
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR r.[ProductId] = @ProductId)
      AND (@AnyStatus = 1 OR r.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (@Pattern IS NULL OR r.[ProductName] LIKE @Pattern OR r.[ReviewerName] LIKE @Pattern OR r.[Title] LIKE @Pattern
           OR r.[Body] LIKE @Pattern)
    ORDER BY
        CASE WHEN @SortBy = 'rating' AND @Desc = 0 THEN r.[Rating] END ASC,
        CASE WHEN @SortBy = 'rating' AND @Desc = 1 THEN r.[Rating] END DESC,
        CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
        CASE WHEN @Desc = 0 THEN r.[CreatedAt] END ASC,
        CASE WHEN @Desc = 1 THEN r.[CreatedAt] END DESC,
        r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT r.[Id], r.[ProductId], r.[VariantId], r.[OrderItemId], r.[SellerOrderId], r.[SellerId], r.[UserId], r.[Rating], r.[Title],
           r.[Body], r.[ReviewerName], r.[ProductName], r.[ProductSlug], r.[ImageUrl], r.[VariantText], r.[IsVerifiedPurchase],
           r.[Status], r.[RejectReason], r.[HelpfulCount], r.[ImageCount], r.[PublishedAt], r.[ModeratedAt], r.[CreatedAt],
           r.[UpdatedAt], r.[RowVer]
    FROM @Page p
    JOIN [reviews].[Reviews] r ON r.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[Reviews] r
    WHERE r.[IsDeleted] = 0
      AND (@UserId IS NULL OR r.[UserId] = @UserId)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR r.[ProductId] = @ProductId)
      AND (@AnyStatus = 1 OR r.[Status] IN (SELECT [Status] FROM @StatusList))
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (@Pattern IS NULL OR r.[ProductName] LIKE @Pattern OR r.[ReviewerName] LIKE @Pattern OR r.[Title] LIKE @Pattern
           OR r.[Body] LIKE @Pattern);

    SELECT ri.[Id], ri.[ReviewId], ri.[Url], ri.[SortOrder]
    FROM @Page p
    JOIN [reviews].[ReviewImages] ri ON ri.[ReviewId] = p.[Id]
    ORDER BY ri.[ReviewId], ri.[SortOrder];
END
GO
