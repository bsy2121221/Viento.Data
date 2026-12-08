-- Records the bank transfer of a Pending settlement: status Paid with the UTR and payment date, and a Payout entry
-- (-NetAmount) in the seller ledger, so the ledger balance goes back down by what was paid.
-- The same UTR cannot be used for another paid settlement (62409). @RowVer: the version that was read (62409 if changed).
-- Returns the settlement row (for the notification).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_MarkPaid]
    @Id        BIGINT,
    @UtrNumber VARCHAR (40),
    @PaidAt    DATETIME2 (3),
    @Note      NVARCHAR (500) = NULL,
    @ByUserId  BIGINT,
    @RowVer    BINARY (8)     = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @UtrNumber = UPPER(LTRIM(RTRIM(@UtrNumber)));
    IF @UtrNumber IS NULL OR LEN(@UtrNumber) < 6
        THROW 62400, N'Finance.UtrRequired|Enter the bank UTR / reference number of the transfer.', 1;
    IF @PaidAt IS NULL OR @PaidAt > DATEADD(MINUTE, 10, SYSUTCDATETIME())
        THROW 62400, N'Finance.InvalidPaidAt|The payment date cannot be in the future.', 1;

    DECLARE @Status TINYINT, @SellerId BIGINT, @Net DECIMAL (12, 2), @Number VARCHAR (12), @Ver BINARY (8);

    BEGIN TRAN;

    SELECT @Status = [Status], @SellerId = [SellerId], @Net = [NetAmount], @Number = [SettlementNumber], @Ver = [RowVer]
    FROM [finance].[Settlements] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @Id;

    IF @Status IS NULL
        THROW 62404, N'Finance.SettlementNotFound|Settlement not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @Ver
        THROW 62409, N'Finance.Concurrency|This settlement was changed by someone else. Reload and try again.', 1;
    IF @Status <> 1
        THROW 62409, N'Finance.SettlementNotPending|Only a pending settlement can be marked as paid.', 1;
    IF EXISTS (SELECT 1 FROM [finance].[Settlements] WHERE [UtrNumber] = @UtrNumber AND [Status] = 2)
        THROW 62409, N'Finance.DuplicateUtr|This UTR is already recorded on another paid settlement.', 1;

    UPDATE [finance].[Settlements]
    SET [Status] = 2, [UtrNumber] = @UtrNumber, [PaidAt] = @PaidAt,
        [Note] = COALESCE(NULLIF(LTRIM(RTRIM(@Note)), N''), [Note]),
        [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @ByUserId
    WHERE [Id] = @Id;

    INSERT INTO [finance].[SellerLedger] ([SellerId], [EntryType], [Amount], [Description], [RefType], [RefId], [AvailableOn],
                                          [SettlementId], [CreatedBy])
    VALUES (@SellerId, 8, -@Net, N'Payout ' + @Number + N' (UTR ' + @UtrNumber + N')', 'Settlement', @Id, @PaidAt, @Id, @ByUserId);

    COMMIT;

    EXEC [finance].[usp_Settlement_Get] @Id = @Id;
END
GO
