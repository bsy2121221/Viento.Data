-- Admin marks a product as featured (shown in home page sections) or not.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_SetFeatured]
    @ProductId  BIGINT,
    @IsFeatured BIT,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [catalog].[Products]
    SET [IsFeatured] = @IsFeatured, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
END
GO
