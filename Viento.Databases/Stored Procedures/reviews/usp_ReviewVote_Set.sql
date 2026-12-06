-- Marks (@Helpful = 1) or unmarks a published review as helpful for the signed-in user, and keeps HelpfulCount in step.
-- Not allowed on the user's own review. Repeating the same vote does nothing.
CREATE OR ALTER PROCEDURE [reviews].[usp_ReviewVote_Set]
    @ReviewId BIGINT,
    @UserId   BIGINT,
    @Helpful  BIT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @AuthorId BIGINT;

    BEGIN TRAN;

    SELECT @AuthorId = [UserId]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [Status] = 2 AND [IsDeleted] = 0;

    IF @AuthorId IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;
    IF @AuthorId = @UserId
        THROW 61400, N'Reviews.OwnReview|You cannot vote on your own review.', 1;

    IF @Helpful = 1 AND NOT EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] WHERE [ReviewId] = @ReviewId AND [UserId] = @UserId)
    BEGIN
        INSERT INTO [reviews].[ReviewVotes] ([ReviewId], [UserId]) VALUES (@ReviewId, @UserId);
        UPDATE [reviews].[Reviews] SET [HelpfulCount] = [HelpfulCount] + 1 WHERE [Id] = @ReviewId;
    END
    ELSE IF @Helpful = 0
    BEGIN
        DELETE FROM [reviews].[ReviewVotes] WHERE [ReviewId] = @ReviewId AND [UserId] = @UserId;
        IF @@ROWCOUNT > 0
            UPDATE [reviews].[Reviews] SET [HelpfulCount] = [HelpfulCount] - 1 WHERE [Id] = @ReviewId AND [HelpfulCount] > 0;
    END

    COMMIT;

    SELECT r.[HelpfulCount],
           CAST(CASE WHEN EXISTS (SELECT 1 FROM [reviews].[ReviewVotes] v WHERE v.[ReviewId] = r.[Id] AND v.[UserId] = @UserId)
                     THEN 1 ELSE 0 END AS BIT) AS [VotedByMe]
    FROM [reviews].[Reviews] r
    WHERE r.[Id] = @ReviewId;
END
GO
