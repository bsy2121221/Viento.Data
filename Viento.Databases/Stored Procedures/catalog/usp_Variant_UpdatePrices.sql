-- Quick price change for a seller's variants (inventory screen). Does not send the product back for review.
CREATE OR ALTER PROCEDURE [catalog].[usp_Variant_UpdatePrices]
    @SellerId BIGINT,
    @Prices   [catalog].[VariantPriceTvp] READONLY,
    @UserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF EXISTS (SELECT 1 FROM @Prices WHERE [SellingPrice] <= 0 OR [Mrp] < [SellingPrice] OR [SellingPrice] > 10000000)
        THROW 53400, N'Catalog.InvalidPrice|The selling price must be more than 0 and not above the MRP.', 1;
    IF EXISTS (SELECT 1 FROM @Prices x
               WHERE NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] pv WHERE pv.[Id] = x.[VariantId] AND pv.[SellerId] = @SellerId AND pv.[IsDeleted] = 0))
        THROW 53404, N'Catalog.VariantNotFound|One of the variants was not found.', 1;

    DECLARE @Products TABLE ([ProductId] BIGINT PRIMARY KEY);

    BEGIN TRAN;

    UPDATE pv
    SET [Mrp] = x.[Mrp], [SellingPrice] = x.[SellingPrice], [UpdatedAt] = @Now, [UpdatedBy] = @UserId
    FROM [catalog].[ProductVariants] pv
    JOIN @Prices x ON x.[VariantId] = pv.[Id]
    WHERE pv.[SellerId] = @SellerId
      AND (pv.[Mrp] <> x.[Mrp] OR pv.[SellingPrice] <> x.[SellingPrice]);

    INSERT INTO @Products ([ProductId])
    SELECT DISTINCT pv.[ProductId] FROM [catalog].[ProductVariants] pv JOIN @Prices x ON x.[VariantId] = pv.[Id];

    DECLARE @Pid BIGINT;
    DECLARE [cur] CURSOR LOCAL FAST_FORWARD FOR SELECT [ProductId] FROM @Products;
    OPEN [cur];
    FETCH NEXT FROM [cur] INTO @Pid;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @Pid;
        UPDATE [catalog].[Products] SET [UpdatedAt] = @Now, [UpdatedBy] = @UserId WHERE [Id] = @Pid;
        FETCH NEXT FROM [cur] INTO @Pid;
    END
    CLOSE [cur];
    DEALLOCATE [cur];

    COMMIT;
END
GO
