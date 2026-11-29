-- One active document of one seller, including its private FileKey (for an authorised download).
-- Both ids are required, so a seller can never read another seller's file.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerDocument_Get]
    @SellerId   BIGINT,
    @DocumentId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [SellerId], [DocType], [FileKey], [FileName], [ContentType], [SizeBytes], [Status], [ReviewNote], [ReviewedAt], [CreatedAt]
    FROM [sellers].[SellerDocuments]
    WHERE [Id] = @DocumentId AND [SellerId] = @SellerId AND [IsDeleted] = 0;
END
GO
