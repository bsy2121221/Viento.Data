-- An invoice (@DocType 'IN') or a credit note ('CN') by id, with what is needed to check who may download it
-- (the buyer's UserId and the SellerId) and to render it again (Data). Credit notes also return the invoice number.
CREATE OR ALTER PROCEDURE [ordering].[usp_Document_Get]
    @DocType CHAR (2),
    @Id      BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @DocType = 'IN'
        SELECT i.[Id], 'IN' AS [DocType], i.[InvoiceNumber] AS [Number], CAST(NULL AS VARCHAR (16)) AS [InvoiceNumber], i.[IssuedAt],
               i.[SellerOrderId], i.[OrderId], i.[SellerId], o.[UserId], o.[OrderNumber], so.[SubOrderNumber], i.[IsInterState],
               i.[TaxableValue], i.[Cgst], i.[Sgst], i.[Igst], i.[Total], i.[Data], i.[FileKey], CAST(NULL AS VARCHAR (20)) AS [RefType]
        FROM [ordering].[Invoices] i
        JOIN [ordering].[Orders] o ON o.[Id] = i.[OrderId]
        JOIN [ordering].[SellerOrders] so ON so.[Id] = i.[SellerOrderId]
        WHERE i.[Id] = @Id;
    ELSE
        SELECT c.[Id], 'CN' AS [DocType], c.[CreditNoteNumber] AS [Number], i.[InvoiceNumber], c.[IssuedAt],
               c.[SellerOrderId], c.[OrderId], c.[SellerId], o.[UserId], o.[OrderNumber], so.[SubOrderNumber], i.[IsInterState],
               c.[TaxableValue], c.[Cgst], c.[Sgst], c.[Igst], c.[Total], c.[Data], c.[FileKey], c.[RefType]
        FROM [ordering].[CreditNotes] c
        JOIN [ordering].[Invoices] i ON i.[Id] = c.[InvoiceId]
        JOIN [ordering].[Orders] o ON o.[Id] = c.[OrderId]
        JOIN [ordering].[SellerOrders] so ON so.[Id] = c.[SellerOrderId]
        WHERE c.[Id] = @Id;
END
GO
