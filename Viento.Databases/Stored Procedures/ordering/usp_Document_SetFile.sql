-- Stores the PDF file key of an invoice (@DocType 'IN') or a credit note ('CN') once it has been rendered.
CREATE OR ALTER PROCEDURE [ordering].[usp_Document_SetFile]
    @DocType CHAR (2),
    @Id      BIGINT,
    @FileKey NVARCHAR (400)
AS
BEGIN
    SET NOCOUNT ON;

    IF @DocType = 'IN'
        UPDATE [ordering].[Invoices] SET [FileKey] = @FileKey WHERE [Id] = @Id;
    ELSE IF @DocType = 'CN'
        UPDATE [ordering].[CreditNotes] SET [FileKey] = @FileKey WHERE [Id] = @Id;
    ELSE
        THROW 57400, N'Ordering.InvalidDocument|Unknown document type.', 1;
END
GO
