-- Admin moderation. @ToStatus: 2 = Publish (from Pending, Rejected or Hidden), 3 = Reject (from Pending; @Reason
-- required), 4 = Hide (from Published). Moving to the status the review already has does nothing (Changed = 0).
-- Returns what the API needs to refresh the product rating and notify the reviewer and the seller.
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Moderate]
    @ReviewId BIGINT,
    @ToStatus TINYINT,
    @Reason   NVARCHAR (300) = NULL,
    @ByUserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ToStatus NOT IN (2, 3, 4)
        THROW 61400, N'Reviews.InvalidStatus|Publish, reject or hide the review.', 1;
    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');
    IF @ToStatus = 3 AND @Reason IS NULL
        THROW 61400, N'Reviews.ReasonRequired|Give the reason for rejecting the review.', 1;

    DECLARE @FromStatus TINYINT;
    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    SELECT @FromStatus = [Status]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [IsDeleted] = 0;

    IF @FromStatus IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;

    DECLARE @Changed BIT = CASE WHEN @FromStatus = @ToStatus THEN 0 ELSE 1 END;

    IF @Changed = 1
    BEGIN
        IF (@ToStatus = 2 AND @FromStatus NOT IN (1, 3, 4))
           OR (@ToStatus = 3 AND @FromStatus <> 1)
           OR (@ToStatus = 4 AND @FromStatus <> 2)
            THROW 61409, N'Reviews.InvalidStatus|The review cannot be moved to that status now.', 1;

        UPDATE [reviews].[Reviews]
        SET [Status] = @ToStatus,
            [RejectReason] = CASE WHEN @ToStatus IN (3, 4) THEN @Reason END,
            [PublishedAt] = CASE WHEN @ToStatus = 2 THEN @Now ELSE [PublishedAt] END,
            [ModeratedBy] = @ByUserId, [ModeratedAt] = @Now
        WHERE [Id] = @ReviewId;
    END

    COMMIT;

    SELECT r.[Id] AS [ReviewId], r.[ProductId], r.[SellerId], r.[UserId], r.[Rating], r.[ProductName], r.[ProductSlug],
           @FromStatus AS [FromStatus], r.[Status] AS [ToStatus], @Changed AS [Changed]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId;
END
GO
