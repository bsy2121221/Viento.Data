-- Seller sends a Draft (or edited Rejected) product for approval: Draft -> Pending, or straight to Live when
-- @AutoApprove = 1 (trusted sellers such as the official store). Checks the product is complete first:
-- at least one image, one active variant, and every required product detail of the category.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_Submit]
    @SellerId    BIGINT,
    @ProductId   BIGINT,
    @AutoApprove BIT = 0,
    @UserId      BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Status TINYINT, @CategoryId INT, @NewStatus TINYINT;

    BEGIN TRAN;

    SELECT @Status = [Status], @CategoryId = [CategoryId]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @Status IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @Status NOT IN (1, 4)
        THROW 53409, N'Catalog.NotSubmittable|Only draft or rejected products can be sent for approval.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductImages] WHERE [ProductId] = @ProductId)
        THROW 53400, N'Catalog.ImageRequired|Add at least one product photo before sending it for approval.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] WHERE [ProductId] = @ProductId AND [IsDeleted] = 0 AND [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|At least one variant must be active.', 1;
    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId AND [IsActive] = 1)
        THROW 53400, N'Catalog.CategoryInactive|The product''s category is no longer available. Choose another category.', 1;

    -- Required non-variant details of the category (own + inherited).
    DECLARE @Required TABLE ([AttributeId] INT PRIMARY KEY);
    WITH [Up] AS
    (
        SELECT [Id], [ParentId], 0 AS [Distance] FROM [catalog].[Categories] WHERE [Id] = @CategoryId
        UNION ALL
        SELECT c.[Id], c.[ParentId], u.[Distance] + 1 FROM [catalog].[Categories] c JOIN [Up] u ON c.[Id] = u.[ParentId]
    ),
    [Ranked] AS
    (
        SELECT ca.[AttributeId], ca.[IsRequired], ROW_NUMBER() OVER (PARTITION BY ca.[AttributeId] ORDER BY u.[Distance]) AS [Rn]
        FROM [Up] u JOIN [catalog].[CategoryAttributes] ca ON ca.[CategoryId] = u.[Id]
    )
    INSERT INTO @Required ([AttributeId])
    SELECT r.[AttributeId]
    FROM [Ranked] r JOIN [catalog].[Attributes] a ON a.[Id] = r.[AttributeId]
    WHERE r.[Rn] = 1 AND r.[IsRequired] = 1 AND a.[IsActive] = 1 AND a.[IsVariantAxis] = 0;

    IF EXISTS (SELECT 1 FROM @Required r
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductAttributeValues] pav WHERE pav.[ProductId] = @ProductId AND pav.[AttributeId] = r.[AttributeId]))
        THROW 53400, N'Catalog.RequiredDetailMissing|Fill in all required product details before sending it for approval.', 1;

    SET @NewStatus = CASE WHEN @AutoApprove = 1 THEN 3 ELSE 2 END;

    UPDATE [catalog].[Products]
    SET [Status] = @NewStatus, [SubmittedAt] = @Now, [ReviewNote] = NULL,
        [ApprovedAt] = CASE WHEN @NewStatus = 3 THEN @Now ELSE [ApprovedAt] END,
        [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    WHERE [Id] = @ProductId;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @Status, @NewStatus,
            CASE WHEN @NewStatus = 3 THEN N'Published (auto-approved seller).' ELSE N'Sent for approval.' END, @UserId, @Now);

    COMMIT;

    SELECT @ProductId AS [Id], @NewStatus AS [Status];
END
GO
