-- Issues a GST credit note against a seller order's invoice (CN/2627/000001, the seller's own series).
-- Idempotent on (RefType, RefId): the same return, cancellation or RTO never gets two credit notes.
-- Result: Id, Number, IssuedAt, IsNew.
CREATE OR ALTER PROCEDURE [ordering].[usp_CreditNote_Create]
    @InvoiceId     BIGINT,
    @SellerOrderId BIGINT,
    @RefType       VARCHAR (20),
    @RefId         BIGINT,
    @IssuedAt      DATETIME2 (3),
    @IsInterState  BIT             = NULL,
    @TaxableValue  DECIMAL (12, 2),
    @Cgst          DECIMAL (12, 2),
    @Sgst          DECIMAL (12, 2),
    @Igst          DECIMAL (12, 2),
    @Total         DECIMAL (12, 2),
    @Data          NVARCHAR (MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Total <> @TaxableValue + @Cgst + @Sgst + @Igst OR @Total < 0
        THROW 57400, N'Ordering.DocumentTotals|The document amounts do not add up.', 1;

    BEGIN TRAN;

    DECLARE @ExistingId BIGINT = (SELECT [Id] FROM [ordering].[CreditNotes] WITH (UPDLOCK, HOLDLOCK) WHERE [RefType] = @RefType AND [RefId] = @RefId);
    IF @ExistingId IS NOT NULL
    BEGIN
        COMMIT;
        SELECT [Id], [CreditNoteNumber] AS [Number], [IssuedAt], CAST(0 AS BIT) AS [IsNew] FROM [ordering].[CreditNotes] WHERE [Id] = @ExistingId;
        RETURN;
    END

    DECLARE @SellerId BIGINT, @OrderId BIGINT;
    SELECT @SellerId = [SellerId], @OrderId = [OrderId] FROM [ordering].[SellerOrders] WHERE [Id] = @SellerOrderId;
    IF @SellerId IS NULL
        THROW 57404, N'Ordering.SellerOrderNotFound|Order not found.', 1;

    -- Financial year (April to March) of the issue date in India time, e.g. '2627'.
    DECLARE @Ist DATETIME2 (3) = DATEADD(MINUTE, 330, @IssuedAt);
    DECLARE @Year INT = YEAR(@Ist) - CASE WHEN MONTH(@Ist) < 4 THEN 1 ELSE 0 END;
    DECLARE @Fy CHAR (4) = RIGHT(CAST(@Year AS VARCHAR (4)), 2) + RIGHT(CAST(@Year + 1 AS VARCHAR (4)), 2);

    DECLARE @Next INT;
    UPDATE [ordering].[DocumentCounters] WITH (UPDLOCK, HOLDLOCK)
    SET @Next = [LastNumber] = [LastNumber] + 1
    WHERE [SellerId] = @SellerId AND [DocType] = 'CN' AND [FinancialYear] = @Fy;
    IF @@ROWCOUNT = 0
    BEGIN
        SET @Next = 1;
        INSERT INTO [ordering].[DocumentCounters] ([SellerId], [DocType], [FinancialYear], [LastNumber]) VALUES (@SellerId, 'CN', @Fy, 1);
    END

    DECLARE @Number VARCHAR (16) = 'CN/' + @Fy + '/' + RIGHT('000000' + CAST(@Next AS VARCHAR (10)), 6);

    INSERT INTO [ordering].[CreditNotes]
        ([InvoiceId], [RefType], [RefId], [SellerOrderId], [OrderId], [SellerId], [CreditNoteNumber], [FinancialYear], [IssuedAt], [TaxableValue], [Cgst], [Sgst], [Igst], [Total], [Data])
    VALUES
        (@InvoiceId, @RefType, @RefId, @SellerOrderId, @OrderId, @SellerId, @Number, @Fy, @IssuedAt, @TaxableValue, @Cgst, @Sgst, @Igst, @Total, @Data);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();
    COMMIT;

    SELECT @Id AS [Id], @Number AS [Number], @IssuedAt AS [IssuedAt], CAST(1 AS BIT) AS [IsNew];
END
GO
