-- A manual ledger entry by a finance admin (credit +, debit -), for example a goodwill credit, a penalty or a correction.
-- It can go into the next settlement straight away (or from @AvailableOn). Returns the new entry id.
CREATE OR ALTER PROCEDURE [finance].[usp_Adjustment_Create]
    @SellerId       BIGINT,
    @Amount         DECIMAL (12, 2),
    @Description    NVARCHAR (300),
    @SubOrderNumber VARCHAR (20)  = NULL,
    @AvailableOn    DATETIME2 (3) = NULL,
    @ByUserId       BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Amount = 0 OR ABS(@Amount) > 1000000
        THROW 62400, N'Finance.InvalidAmount|Enter an amount other than zero (up to 10 lakh).', 1;
    IF LEN(LTRIM(RTRIM(ISNULL(@Description, N'')))) < 3
        THROW 62400, N'Finance.ReasonRequired|Enter the reason for the adjustment.', 1;
    IF NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [Id] = @SellerId)
        THROW 62404, N'Finance.SellerNotFound|Seller not found.', 1;

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [SubOrderNumber],
                                          [AvailableOn], [CreatedBy])
    VALUES (@SellerId, 7, @Amount, LTRIM(RTRIM(@Description)), 'Manual', NULL, NULLIF(LTRIM(RTRIM(@SubOrderNumber)), ''),
            ISNULL(@AvailableOn, SYSUTCDATETIME()), @ByUserId);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [Id];
END
GO
