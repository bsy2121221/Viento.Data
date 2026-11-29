-- Sets the photo order of a seller's product. @ImageIds must list every photo once; Ordinal = new position.
-- The first photo becomes the primary image.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Reorder]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @ImageIds  [catalog].[IdListTvp] READONLY,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
                   WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0)
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;

    IF (SELECT COUNT(*) FROM @ImageIds) <> (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId)
       OR EXISTS (SELECT 1 FROM @ImageIds i WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] pi WHERE pi.[Id] = i.[Id] AND pi.[ProductId] = @ProductId))
        THROW 53400, N'Catalog.InvalidImageOrder|Send every photo of the product exactly once.', 1;

    UPDATE pi
    SET [SortOrder] = i.[Ordinal]
    FROM [catalog].[ProductImages] pi
    JOIN @ImageIds i ON i.[Id] = pi.[Id];

    UPDATE [catalog].[Products] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;
END
GO
