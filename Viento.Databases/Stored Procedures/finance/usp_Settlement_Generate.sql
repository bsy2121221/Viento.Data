-- Settlement run: for each seller (or only @SellerId) groups every unsettled ledger entry available on or before
-- @PeriodTo into one new Pending settlement, when the total is at least @MinAmount (smaller or negative balances are
-- carried forward). Safe to run again: entries already in a settlement are never picked twice.
-- Only Approved sellers (suspended sellers' payouts are held) with an active payout bank account are settled; the
-- official store is skipped unless @IncludeOfficialStore = 1 (its money is VIENTO's own).
-- Reads sellers.Sellers and sellers.SellerBankAccounts (status check and bank snapshot, see README).
-- Returns the settlements created.
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Generate]
    @PeriodTo            DATETIME2 (3),
    @SellerId            BIGINT          = NULL,
    @MinAmount           DECIMAL (12, 2) = 1,
    @IncludeOfficialStore BIT            = 0,
    @Note                NVARCHAR (500)  = NULL,
    @ByUserId            BIGINT          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @PeriodTo > SYSUTCDATETIME()
        SET @PeriodTo = SYSUTCDATETIME();
    IF @MinAmount IS NULL OR @MinAmount < 1
        SET @MinAmount = 1;

    DECLARE @Created TABLE ([Id] BIGINT PRIMARY KEY);
    DECLARE @Candidates TABLE ([SellerId] BIGINT PRIMARY KEY);

    BEGIN TRAN;

    INSERT INTO @Candidates ([SellerId])
    SELECT l.[SellerId]
    FROM [finance].[SellerLedger] l WITH (UPDLOCK, HOLDLOCK)
    JOIN [sellers].[Sellers] s ON s.[Id] = l.[SellerId]
    WHERE l.[SettlementId] IS NULL
      AND l.[AvailableOn] <= @PeriodTo
      AND (@SellerId IS NULL OR l.[SellerId] = @SellerId)
      AND s.[Status] = 5
      AND (@IncludeOfficialStore = 1 OR s.[IsOfficialStore] = 0)
      AND EXISTS (SELECT 1 FROM [sellers].[SellerBankAccounts] b WHERE b.[SellerId] = s.[Id] AND b.[IsDeleted] = 0)
    GROUP BY l.[SellerId]
    HAVING SUM(l.[Amount]) >= @MinAmount;

    DECLARE @Seller BIGINT, @Id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT [SellerId] FROM @Candidates ORDER BY [SellerId];
    OPEN c;
    FETCH NEXT FROM c INTO @Seller;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        INSERT INTO [finance].[Settlements] ([SellerId], [PeriodFrom], [PeriodTo], [EntryCount], [OrderCount], [Gross], [Deductions],
                                             [NetAmount], [BankHolderName], [BankAccountLast4], [BankIfsc], [BankName], [Note], [CreatedBy])
        SELECT @Seller, MIN(l.[AvailableOn]), @PeriodTo, COUNT(*), COUNT(DISTINCT l.[SellerOrderId]),
               SUM(CASE WHEN l.[Amount] > 0 THEN l.[Amount] ELSE 0 END),
               -SUM(CASE WHEN l.[Amount] < 0 THEN l.[Amount] ELSE 0 END),
               SUM(l.[Amount]), b.[HolderName], b.[AccountNoLast4], b.[Ifsc], b.[BankName], @Note, @ByUserId
        FROM [finance].[SellerLedger] l
        OUTER APPLY (SELECT TOP (1) ba.[HolderName], ba.[AccountNoLast4], ba.[Ifsc], ba.[BankName]
                     FROM [sellers].[SellerBankAccounts] ba
                     WHERE ba.[SellerId] = @Seller AND ba.[IsDeleted] = 0
                     ORDER BY ba.[IsPrimary] DESC, ba.[IsVerified] DESC, ba.[Id] DESC) b
        WHERE l.[SellerId] = @Seller AND l.[SettlementId] IS NULL AND l.[AvailableOn] <= @PeriodTo
        GROUP BY b.[HolderName], b.[AccountNoLast4], b.[Ifsc], b.[BankName];

        SET @Id = SCOPE_IDENTITY();

        UPDATE [finance].[SellerLedger]
        SET [SettlementId] = @Id
        WHERE [SellerId] = @Seller AND [SettlementId] IS NULL AND [AvailableOn] <= @PeriodTo;

        INSERT INTO @Created ([Id]) VALUES (@Id);
        FETCH NEXT FROM c INTO @Seller;
    END
    CLOSE c;
    DEALLOCATE c;

    COMMIT;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankAccountLast4], st.[BankIfsc], st.[CreatedAt]
    FROM @Created c2
    JOIN [finance].[Settlements] st ON st.[Id] = c2.[Id]
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    ORDER BY st.[Id];
END
GO
