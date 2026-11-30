-- Records that a signed-in customer opened a product page, keeping only the latest @Keep products.
CREATE OR ALTER PROCEDURE [cart].[usp_RecentlyViewed_Add]
    @UserId    BIGINT,
    @ProductId BIGINT,
    @Keep      INT = 30
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE [cart].[RecentlyViewed] WITH (UPDLOCK, HOLDLOCK)
    SET [ViewedAt] = @Now
    WHERE [UserId] = @UserId AND [ProductId] = @ProductId;

    IF @@ROWCOUNT = 0
        INSERT INTO [cart].[RecentlyViewed] ([UserId], [ProductId], [ViewedAt]) VALUES (@UserId, @ProductId, @Now);

    ;WITH [Old] AS
    (
        SELECT ROW_NUMBER() OVER (ORDER BY [ViewedAt] DESC) AS [Rn]
        FROM [cart].[RecentlyViewed]
        WHERE [UserId] = @UserId
    )
    DELETE FROM [Old] WHERE [Rn] > @Keep;

    COMMIT;
END
GO
