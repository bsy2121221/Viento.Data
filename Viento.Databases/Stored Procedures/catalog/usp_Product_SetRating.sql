-- Stores a product's rating summary (average and count of published reviews, calculated by
-- reviews.usp_Review_ProductStats). Called by the API in the same unit of work as the review change. Does not touch
-- UpdatedAt or the moderation status: a rating is not a product edit.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_SetRating]
    @ProductId   BIGINT,
    @AvgRating   DECIMAL (3, 2),
    @RatingCount INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [catalog].[Products]
    SET [AvgRating] = CASE WHEN @RatingCount > 0 THEN @AvgRating ELSE 0 END,
        [RatingCount] = CASE WHEN @RatingCount > 0 THEN @RatingCount ELSE 0 END
    WHERE [Id] = @ProductId;

    IF @@ROWCOUNT = 0
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
END
GO
