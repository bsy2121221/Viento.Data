-- Moderation and seller visibility actions. @SellerId is set for seller actions (and restricts to their product),
-- NULL for admin actions. Allowed changes:
--   Admin:  Pending -> Live (approve), Pending -> Rejected (reason required), Live -> Disabled (reason required),
--           Disabled -> Live (reinstate).
--   Seller: Live -> Paused, Paused -> Live (only when the product was approved before), Pending -> Draft (withdraw).
-- @RowVer (optional) stops two admins acting on the same product at once.
CREATE OR ALTER PROCEDURE [catalog].[usp_Product_ChangeStatus]
    @ProductId BIGINT,
    @SellerId  BIGINT          = NULL,
    @ToStatus  TINYINT,
    @Reason    NVARCHAR (1000) = NULL,
    @RowVer    BINARY (8)      = NULL,
    @ByUserId  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @From TINYINT, @ApprovedAt DATETIME2 (3), @OwnerSellerId BIGINT, @Allowed BIT = 0;

    SET @Reason = NULLIF(LTRIM(RTRIM(@Reason)), N'');

    BEGIN TRAN;

    SELECT @From = [Status], @ApprovedAt = [ApprovedAt], @OwnerSellerId = [SellerId]
    FROM [catalog].[Products] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @ProductId AND [IsDeleted] = 0 AND (@SellerId IS NULL OR [SellerId] = @SellerId);

    IF @From IS NULL
        THROW 53404, N'Catalog.ProductNotFound|Product not found.', 1;
    IF @RowVer IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Id] = @ProductId AND [RowVer] = @RowVer)
        THROW 53409, N'Catalog.ProductChanged|This product was changed meanwhile. Reload and try again.', 1;

    IF @SellerId IS NULL
        SET @Allowed = CASE
            WHEN @From = 2 AND @ToStatus IN (3, 4) THEN 1
            WHEN @From = 3 AND @ToStatus = 5 THEN 1
            WHEN @From = 5 AND @ToStatus = 3 THEN 1
            ELSE 0 END;
    ELSE
        SET @Allowed = CASE
            WHEN @From = 3 AND @ToStatus = 6 THEN 1
            WHEN @From = 6 AND @ToStatus = 3 AND @ApprovedAt IS NOT NULL THEN 1
            WHEN @From = 2 AND @ToStatus = 1 THEN 1
            ELSE 0 END;

    IF @Allowed = 0
        THROW 53409, N'Catalog.InvalidStatusChange|This action is not possible in the product''s current status.', 1;
    IF @ToStatus IN (4, 5) AND @Reason IS NULL
        THROW 53400, N'Catalog.ReasonRequired|Give a reason; the seller will see it.', 1;
    IF @ToStatus = 3 AND NOT EXISTS (SELECT 1 FROM [catalog].[ProductVariants] WHERE [ProductId] = @ProductId AND [IsDeleted] = 0 AND [IsActive] = 1)
        THROW 53400, N'Catalog.ActiveVariantRequired|The product has no active variant.', 1;

    UPDATE [catalog].[Products]
    SET [Status] = @ToStatus,
        [ReviewNote] = CASE WHEN @ToStatus IN (4, 5) THEN @Reason WHEN @ToStatus = 3 AND @SellerId IS NULL THEN NULL ELSE [ReviewNote] END,
        [ApprovedAt] = CASE WHEN @ToStatus = 3 AND @From = 2 THEN @Now ELSE [ApprovedAt] END,
        [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    WHERE [Id] = @ProductId;

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, @From, @ToStatus, @Reason, @ByUserId, @Now);

    COMMIT;

    SELECT p.[Id], p.[ProductCode], p.[Name], p.[SellerId], @From AS [FromStatus], p.[Status] AS [ToStatus], p.[ReviewNote]
    FROM [catalog].[Products] p WHERE p.[Id] = @ProductId;
END
GO
