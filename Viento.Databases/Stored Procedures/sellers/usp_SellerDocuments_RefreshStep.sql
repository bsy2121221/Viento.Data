-- Internal helper: recomputes the Documents step (7).
-- Required: PAN card (2) and cancelled cheque (3) always, plus the GST certificate (1) when a GSTIN is saved.
-- A rejected file does not count, so the seller has to upload it again before resubmitting.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocuments_RefreshStep]
    @SellerId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HasGstin BIT =
        CASE WHEN EXISTS (SELECT 1 FROM [sellers].[SellerBusinessDetails] WHERE [SellerId] = @SellerId AND [Gstin] IS NOT NULL)
             THEN 1 ELSE 0 END;

    DECLARE @Complete BIT =
        CASE WHEN EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 2 AND [IsDeleted] = 0 AND [Status] <> 3)
              AND EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 3 AND [IsDeleted] = 0 AND [Status] <> 3)
              AND (@HasGstin = 0
                   OR EXISTS (SELECT 1 FROM [sellers].[SellerDocuments] WHERE [SellerId] = @SellerId AND [DocType] = 1 AND [IsDeleted] = 0 AND [Status] <> 3))
             THEN 1 ELSE 0 END;

    EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 7, @Done = @Complete;
END
GO
