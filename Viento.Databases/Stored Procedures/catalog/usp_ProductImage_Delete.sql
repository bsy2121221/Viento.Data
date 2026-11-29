-- Removes a photo from a seller's product and returns its FileKey (NULL for seeded images) so the file can be deleted.
-- A live or pending product must keep at least one photo.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Delete]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @ImageId   BIGINT,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status TINYINT, @FileKey NVARCHAR (300);

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] WHERE [Id] = @ImageId AND [ProductId] = @ProductId)
        THROW 53404, N'Catalog.ImageNotFound|Photo not found.', 1;
    IF @Status IN (2, 3) AND (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId) <= 1
        THROW 53409, N'Catalog.LastImage|A live or pending product needs at least one photo. Add another photo first.', 1;

    SELECT @FileKey = [FileKey] FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;
    DELETE FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;

    UPDATE [catalog].[Products] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT @FileKey AS [FileKey];
END
GO
