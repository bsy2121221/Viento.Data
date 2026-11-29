-- Seller deletes a product that is not live (pause it first). Soft delete: orders and stock history keep their rows.
-- The product's variants are soft-deleted too, so their SKUs can be reused.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Delete]
    @SellerId  BIGINT,
    @ProductId BIGINT,
    @UserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME(), @Status TINYINT;

    BEGIN TRAN;

    SELECT @Status = [Status]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @Status = 3
        THROW 53409, N'Catalog.ProductIsLive|Pause the product before deleting it.', 1;

    UPDATE [catalog].[Products]
    SET [IsDeleted] = 1, [DeletedAt] = @Now, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId;

    UPDATE [catalog].[ProductVariants]
    SET [IsDeleted] = 1, [IsActive] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [ProductId] = @ProductId AND [IsDeleted] = 0;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @Status, @Status, N'Deleted by the seller.', @UserId, @Now);

    COMMIT;
END
GO
