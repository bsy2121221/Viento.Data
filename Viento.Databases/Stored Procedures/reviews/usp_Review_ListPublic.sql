-- Published reviews of a product for the product page. Filters: @Rating (exact stars), @WithPhotos.
-- @SortBy: 'recent' (default), 'helpful', 'rating_high', 'rating_low'. @ViewerUserId marks the reviews the viewer
-- found helpful (VotedByMe) and their own (IsMine).
-- Results: 1 reviews of the page, 2 TotalCount, 3 photos of those reviews.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_ListPublic]
    @ProductId    BIGINT,
    @Rating       TINYINT     = NULL,
    @WithPhotos   BIT         = 0,
    @ViewerUserId BIGINT      = NULL,
    @PageNumber   INT         = 1,
    @PageSize     INT         = 10,
    @SortBy       VARCHAR (20) = NULL,
    @SortDir      VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT r.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
               CASE WHEN @SortBy = 'rating_high' THEN r.[Rating] END DESC,
               CASE WHEN @SortBy = 'rating_low' THEN r.[Rating] END ASC,
               r.[PublishedAt] DESC, r.[Id] DESC)
    FROM [reviews].[Reviews] r
    WHERE r.[ProductId] = @ProductId AND r.[Status] = 2 AND r.[IsDeleted] = 0
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (ISNULL(@WithPhotos, 0) = 0 OR r.[ImageCount] > 0)
    ORDER BY
        CASE WHEN @SortBy = 'helpful' THEN r.[HelpfulCount] END DESC,
        CASE WHEN @SortBy = 'rating_high' THEN r.[Rating] END DESC,
        CASE WHEN @SortBy = 'rating_low' THEN r.[Rating] END ASC,
        r.[PublishedAt] DESC, r.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT r.[Id], r.[ProductId], r.[Rating], r.[Title], r.[Body], r.[ReviewerName], r.[VariantText], r.[IsVerifiedPurchase],
           r.[HelpfulCount], r.[PublishedAt], r.[CreatedAt], r.[UpdatedAt],
           CAST(CASE WHEN @ViewerUserId IS NOT NULL AND EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] v
                                                                WHERE v.[ReviewId] = r.[Id] AND v.[UserId] = @ViewerUserId)
                     THEN 1 ELSE 0 END AS BIT) AS [VotedByMe],
           CAST(CASE WHEN r.[UserId] = @ViewerUserId THEN 1 ELSE 0 END AS BIT) AS [IsMine]
    FROM @Page p
    JOIN [reviews].[Reviews] r ON r.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[Reviews] r
    WHERE r.[ProductId] = @ProductId AND r.[Status] = 2 AND r.[IsDeleted] = 0
      AND (@Rating IS NULL OR r.[Rating] = @Rating)
      AND (ISNULL(@WithPhotos, 0) = 0 OR r.[ImageCount] > 0);

    SELECT ri.[Id], ri.[ReviewId], ri.[Url], ri.[SortOrder]
    FROM @Page p
    JOIN [reviews].[ReviewImages] ri ON ri.[ReviewId] = p.[Id]
    ORDER BY ri.[ReviewId], ri.[SortOrder];
END
GO
