-- Creates (@ReviewId NULL) or edits the buyer's review of one order line, and replaces its photos.
-- The API has already checked the verified-purchase rule (ordering.usp_OrderItem_GetForReview) and passes the
-- display snapshots. A new or edited review is Pending, or Published at once when @Publish = 1 (Reviews:AutoPublish).
-- Edit: only the author (@UserId), and only while @RowVer matches (when given).
-- Results: 1 the saved review (ReviewId, Status, PreviousStatus: NULL for a new review, ProductId),
--          2 storage keys of photos no longer used (the API deletes the files after commit).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Save]
    @ReviewId      BIGINT          = NULL,
    @UserId        BIGINT,
    @OrderItemId   BIGINT,
    @ProductId     BIGINT,
    @VariantId     BIGINT          = NULL,
    @SellerOrderId BIGINT,
    @SellerId      BIGINT,
    @Rating        TINYINT,
    @Title         NVARCHAR (150)  = NULL,
    @Body          NVARCHAR (2000) = NULL,
    @ReviewerName  NVARCHAR (60),
    @ProductName   NVARCHAR (200),
    @ProductSlug   VARCHAR (160)   = NULL,
    @ImageUrl      NVARCHAR (500)  = NULL,
    @VariantText   NVARCHAR (120)  = NULL,
    @Images        [reviews].[ReviewImageTvp] READONLY,
    @Publish       BIT             = 0,
    @RowVer        BINARY (8)      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Rating NOT BETWEEN 1 AND 5
        THROW 61400, N'Reviews.InvalidRating|Choose a rating from 1 to 5 stars.', 1;
    IF (SELECT COUNT(*) FROM @Images) > 5
        THROW 61400, N'Reviews.TooManyPhotos|Attach up to 5 photos.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Status TINYINT = CASE WHEN @Publish = 1 THEN 2 ELSE 1 END;
    DECLARE @PreviousStatus TINYINT = NULL;
    DECLARE @Removed TABLE ([FileKey] NVARCHAR (400));

    SET @Title = NULLIF(LTRIM(RTRIM(@Title)), N'');
    SET @Body = NULLIF(LTRIM(RTRIM(@Body)), N'');

    BEGIN TRAN;

    IF @ReviewId IS NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK) WHERE [OrderItemId] = @OrderItemId AND [IsDeleted] = 0)
            THROW 61409, N'Reviews.AlreadyReviewed|You have already reviewed this item. Edit your review instead.', 1;

        INSERT INTO [reviews].[Reviews]
            ([ProductId], [VariantId], [OrderItemId], [SellerOrderId], [SellerId], [UserId], [Rating], [Title], [Body], [ReviewerName],
             [ProductName], [ProductSlug], [ImageUrl], [VariantText], [Status], [PublishedAt], [ImageCount], [CreatedAt], [CreatedBy])
        VALUES
            (@ProductId, @VariantId, @OrderItemId, @SellerOrderId, @SellerId, @UserId, @Rating, @Title, @Body, @ReviewerName,
             @ProductName, @ProductSlug, @ImageUrl, @VariantText, @Status, CASE WHEN @Status = 2 THEN @Now END,
             (SELECT COUNT(*) FROM @Images), @Now, @UserId);
        SET @ReviewId = SCOPE_IDENTITY();
    END
    ELSE
    BEGIN
        DECLARE @CurrentRowVer BINARY (8);
        SELECT @PreviousStatus = [Status], @CurrentRowVer = [RowVer]
        FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
        WHERE [Id] = @ReviewId AND [UserId] = @UserId AND [IsDeleted] = 0;

        IF @PreviousStatus IS NULL
            THROW 61404, N'Reviews.NotFound|Review not found.', 1;
        IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
            THROW 61409, N'Reviews.Changed|This review was changed elsewhere. Reload it and try again.', 1;

        UPDATE [reviews].[Reviews]
        SET [Rating] = @Rating, [Title] = @Title, [Body] = @Body, [ReviewerName] = @ReviewerName,
            [Status] = @Status, [RejectReason] = NULL, [PublishedAt] = CASE WHEN @Status = 2 THEN @Now END,
            [ModeratedBy] = NULL, [ModeratedAt] = NULL, [ImageCount] = (SELECT COUNT(*) FROM @Images),
            [UpdatedAt] = @Now, [UpdatedBy] = @UserId
        WHERE [Id] = @ReviewId;

        INSERT INTO @Removed ([FileKey])
        SELECT ri.[FileKey] FROM [reviews].[ReviewImages] ri
        WHERE ri.[ReviewId] = @ReviewId AND NOT EXISTS (SELECT 1 FROM @Images i WHERE i.[FileKey] = ri.[FileKey]);

        DELETE FROM [reviews].[ReviewImages] WHERE [ReviewId] = @ReviewId;
    END

    INSERT INTO [reviews].[ReviewImages] ([ReviewId], [FileKey], [Url], [ContentType], [SortOrder], [CreatedAt])
    SELECT @ReviewId, i.[FileKey], i.[Url], i.[ContentType], i.[SortOrder], @Now FROM @Images i;

    COMMIT;

    SELECT @ReviewId AS [ReviewId], @Status AS [Status], @PreviousStatus AS [PreviousStatus], @ProductId AS [ProductId];
    SELECT [FileKey] FROM @Removed;
END
GO
