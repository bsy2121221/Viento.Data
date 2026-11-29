-- Records an uploaded KYC document (the file is already in private storage). A previous file of the same
-- type is soft-deleted (kept for audit). Recomputes the Documents step and returns the new document row.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Add]
    @SellerId    BIGINT,
    @DocType     TINYINT,
    @FileKey     VARCHAR (300),
    @FileName    NVARCHAR (255),
    @ContentType VARCHAR (100),
    @SizeBytes   BIGINT,
    @CreatedBy   BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @DocumentId BIGINT;

    IF @DocType NOT BETWEEN 1 AND 5
        THROW 54400, N'Sellers.InvalidDocumentType|Unknown document type.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerDocuments]
    SET [IsDeleted] = 1, [DeletedAt] = @Now
    WHERE [SellerId] = @SellerId AND [DocType] = @DocType AND [IsDeleted] = 0;

    INSERT INTO [sellers].[SellerDocuments] ([SellerId], [DocType], [FileKey], [FileName], [ContentType], [SizeBytes], [Status], [CreatedAt], [CreatedBy])
    VALUES (@SellerId, @DocType, @FileKey, @FileName, @ContentType, @SizeBytes, 1, @Now, @CreatedBy);

    SET @DocumentId = SCOPE_IDENTITY();

    EXEC [sellers].[usp_SellerDocuments_RefreshStep] @SellerId = @SellerId;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @CreatedBy WHERE [Id] = @SellerId;

    COMMIT;

    SELECT [Id], [DocType], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [Id] = @DocumentId;
END
GO
