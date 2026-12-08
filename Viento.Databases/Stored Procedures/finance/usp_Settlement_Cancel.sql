-- Cancels a Pending settlement (e.g. wrong bank details or an entry under dispute). Its ledger entries are released
-- and go into the next settlement run. A paid settlement cannot be cancelled (post an adjustment instead).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Cancel]
    @Id       BIGINT,
    @Reason   NVARCHAR (500),
    @ByUserId BIGINT,
    @RowVer   BINARY (8) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF LEN(LTRIM(RTRIM(ISNULL(@Reason, N'')))) < 3
        THROW 62400, N'Finance.ReasonRequired|Enter why the settlement is cancelled.', 1;

    DECLARE @Status TINYINT, @Ver BINARY (8);

    BEGIN TRAN;

    SELECT @Status = [Status], @Ver = [RowVer] FROM [finance].[Settlements] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;

    IF @Status IS NULL
        THROW 62404, N'Finance.SettlementNotFound|Settlement not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @Ver
        THROW 62409, N'Finance.Concurrency|This settlement was changed by someone else. Reload and try again.', 1;
    IF @Status <> 1
        THROW 62409, N'Finance.SettlementNotPending|Only a pending settlement can be cancelled.', 1;

    UPDATE [finance].[SellerLedger] SET [SettlementId] = NULL WHERE [SettlementId] = @Id;

    UPDATE [finance].[Settlements]
    SET [Status] = 3, [Note] = LTRIM(RTRIM(@Reason)), [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    COMMIT;

    EXEC [finance].[usp_Settlement_Get] @Id = @Id;
END
GO
