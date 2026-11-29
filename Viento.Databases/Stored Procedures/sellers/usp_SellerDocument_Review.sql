-- Admin marks one KYC document Approved (2) or Rejected (3, note required). Only while the application is
-- Submitted or UnderReview. A rejected document re-opens the seller's Documents step.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Review]
    @SellerId   BIGINT,
    @DocumentId BIGINT,
    @Status     TINYINT,
    @Note       NVARCHAR (500) = NULL,
    @ReviewedBy BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @SellerStatus TINYINT;
    SET @Note = NULLIF(LTRIM(RTRIM(@Note)), N'');

    IF @Status NOT IN (2, 3)
        THROW 54400, N'Sellers.InvalidDocumentStatus|A document can only be approved or rejected.', 1;

    IF @Status = 3 AND @Note IS NULL
        THROW 54400, N'Sellers.ReasonRequired|Enter why the document is rejected. The seller will see it.', 1;

    BEGIN TRAN;

    SELECT @SellerStatus = [Status] FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @SellerId;

    IF @SellerStatus IS NULL
        THROW 54404, N'Sellers.NotFound|Seller not found.', 1;

    IF @SellerStatus NOT IN (2, 3)
        THROW 54409, N'Sellers.NotUnderReview|Documents can be reviewed only while the application is submitted or under review.', 1;

    UPDATE [sellers].[SellerDocuments]
    SET [Status] = @Status, [ReviewNote] = @Note, [ReviewedAt] = @Now, [ReviewedBy] = @ReviewedBy
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        THROW 54404, N'Sellers.DocumentNotFound|Document not found.', 1;

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    COMMIT;
END
GO
