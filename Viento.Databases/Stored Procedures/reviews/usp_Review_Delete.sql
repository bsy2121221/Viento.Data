-- Deletes (soft) the buyer's own review and its photos. The order line can then be reviewed again.
-- Results: 1 ProductId, PreviousStatus (the API refreshes the product rating when it was published),
--          2 storage keys of the photos (the API deletes the files after commit).
CREATE OR ALTER PROCEDURE [reviews].[usp_Review_Delete]
    @ReviewId BIGINT,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ProductId BIGINT, @PreviousStatus TINYINT;
    DECLARE @Removed TABLE ([FileKey] NVARCHAR (400));

    BEGIN TRAN;

    SELECT @ProductId = [ProductId], @PreviousStatus = [Status]
    FROM [reviews].[Reviews] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ReviewId AND [UserId] = @UserId AND [IsDeleted] = 0;

    IF @ProductId IS NULL
        THROW 61404, N'Reviews.NotFound|Review not found.', 1;

    UPDATE [reviews].[Reviews]
    SET [IsDeleted] = 1, [DeletedAt] = SYSUTCDATETIME(), [ImageCount] = 0, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @ReviewId;

    DELETE FROM [reviews].[ReviewImages] OUTPUT deleted.[FileKey] INTO @Removed WHERE [ReviewId] = @ReviewId;

    COMMIT;

    SELECT @ProductId AS [ProductId], @PreviousStatus AS [PreviousStatus];
    SELECT [FileKey] FROM @Removed;
END
GO
