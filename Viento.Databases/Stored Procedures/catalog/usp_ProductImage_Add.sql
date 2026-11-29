-- Adds a photo to a seller's product (at most 10). A new photo on a live product sends it back for review unless
-- @AutoApprove = 1. @AttributeValueId optionally ties the photo to a colour used by the product's variants.
CREATE OR ALTER PROCEDURE [catalog].[usp_ProductImage_Add]
    @SellerId         BIGINT,
    @ProductId        BIGINT,
    @FileKey          NVARCHAR (300) = NULL,
    @Url              NVARCHAR (500),
    @AltText          NVARCHAR (200) = NULL,
    @AttributeValueId INT            = NULL,
    @SizeBytes        BIGINT         = NULL,
    @AutoApprove      BIT            = 0,
    @UserId           BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME(), @Status TINYINT, @ImageId BIGINT;

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF (SELECT COUNT(*) FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId) >= 10
        THROW 53400, N'Catalog.TooManyImages|A product can have at most 10 photos.', 1;
    IF @AttributeValueId IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM [catalog].[VariantAttributeValues] vav
        JOIN [catalog].[ProductVariants] pv ON pv.[Id] = vav.[VariantId]
        WHERE pv.[ProductId] = @ProductId AND pv.[IsDeleted] = 0 AND vav.[AttributeValueId] = @AttributeValueId)
        THROW 53400, N'Catalog.InvalidImageOption|The photo can only be linked to an option this product''s variants use.', 1;

    INSERT INTO [catalog].[ProductImages] ([ProductId], [AttributeValueId], [FileKey], [Url], [AltText], [SizeBytes], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @AttributeValueId, @FileKey, @Url, NULLIF(LTRIM(RTRIM(@AltText)), N''), @SizeBytes,
            ISNULL((SELECT MAX([SortOrder]) + 1 FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId), 0), @Now, @UserId);
    SET @ImageId = SCOPE_IDENTITY();

    IF @Status = 3 AND @AutoApprove = 0
    BEGIN
        UPDATE [catalog].[Products] SET [Status] = 2, [SubmittedAt] = @Now WHERE [Id] = @ProductId;
        INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@ProductId, 3, 2, N'New photo added; sent for review again.', @UserId, @Now);
    END

    UPDATE [catalog].[Products] SET [UpdatedAt] = @Now, [UpdatedBy] = @UserId WHERE [Id] = @ProductId;
    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;

    COMMIT;

    SELECT [Id], [ProductId], [AttributeValueId], [Url], [AltText], [SortOrder] FROM [catalog].[ProductImages] WHERE [Id] = @ImageId;
END
GO
