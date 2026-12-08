-- Records that the courier paid VIENTO the cash for these COD collections (one remittance reference, e.g. the courier's
-- remittance id or the bank UTR). Collections already remitted are left as they are. Returns how many were updated and
-- their total.
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_MarkRemitted]
    @Ids           [catalog].[IdListTvp] READONLY,
    @RemittanceRef VARCHAR (60),
    @RemittedAt    DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    SET @RemittanceRef = UPPER(LTRIM(RTRIM(@RemittanceRef)));
    IF @RemittanceRef IS NULL OR LEN(@RemittanceRef) < 4
        THROW 58400, N'Payments.RemittanceRefRequired|Enter the courier remittance reference or bank UTR.', 1;
    IF @RemittedAt IS NULL OR @RemittedAt > DATEADD(MINUTE, 10, SYSUTCDATETIME())
        THROW 58400, N'Payments.InvalidRemittedAt|The remittance date cannot be in the future.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Ids)
        THROW 58400, N'Payments.NothingSelected|Select at least one collection.', 1;

    DECLARE @Updated TABLE ([Amount] DECIMAL (12, 2));

    UPDATE c
    SET [RemittedAt] = @RemittedAt, [RemittanceRef] = @RemittanceRef
    OUTPUT inserted.[Amount] INTO @Updated ([Amount])
    FROM [payments].[CodCollections] c
    JOIN @Ids i ON i.[Id] = c.[Id]
    WHERE c.[RemittedAt] IS NULL;

    SELECT COUNT(*) AS [Updated], ISNULL(SUM([Amount]), 0) AS [Amount] FROM @Updated;
END
GO
