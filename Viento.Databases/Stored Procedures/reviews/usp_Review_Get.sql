-- One review (not deleted) with its photos. @UserId restricts it to the author.
-- Results: 1 review, 2 photos (with storage keys, used when editing).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Get]
    @ReviewId BIGINT,
    @UserId   BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[ProductId], r.[VariantId], r.[OrderItemId], r.[SellerOrderId], r.[SellerId], r.[UserId], r.[Rating], r.[Title],
           r.[Body], r.[ReviewerName], r.[ProductName], r.[ProductSlug], r.[ImageUrl], r.[VariantText], r.[IsVerifiedPurchase],
           r.[Status], r.[RejectReason], r.[HelpfulCount], r.[ImageCount], r.[PublishedAt], r.[ModeratedAt], r.[CreatedAt],
           r.[UpdatedAt], r.[RowVer]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId AND r.[IsDeleted] = 0 AND (@UserId IS NULL OR r.[UserId] = @UserId);

    SELECT ri.[Id], ri.[ReviewId], ri.[FileKey], ri.[Url], ri.[ContentType], ri.[SortOrder]
    FROM [reviews].[ReviewImages] ri
    JOIN [reviews].[Reviews] r ON r.[Id] = ri.[ReviewId]
    WHERE ri.[ReviewId] = @ReviewId AND r.[IsDeleted] = 0 AND (@UserId IS NULL OR r.[UserId] = @UserId)
    ORDER BY ri.[SortOrder];
END
GO
