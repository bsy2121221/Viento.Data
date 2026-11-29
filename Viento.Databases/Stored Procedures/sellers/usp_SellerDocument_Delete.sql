-- Removes one of the seller's own documents (soft delete) and recomputes the Documents step.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Delete]
    @SellerId   BIGINT,
    @DocumentId BIGINT,
    @UpdatedBy  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerDocuments]
    SET [IsDeleted] = 1, [DeletedAt] = @Now
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.DocumentNotFound|Document not found.', 1;

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
