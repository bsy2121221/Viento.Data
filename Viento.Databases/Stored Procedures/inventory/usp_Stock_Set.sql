-- Sets absolute stock levels for a seller's variants and records a movement for every change.
-- @AllowCreate = 1 (product save) creates missing stock rows for new variants; the caller has just saved those
-- variants for @SellerId. @AllowCreate = 0 (bulk update) only updates rows the seller already owns.
-- @Reason: 1 = Initial, 2 = Restock, 3 = Adjustment. On-hand stock cannot go below what is reserved for checkouts.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Set]
    @SellerId    BIGINT,
    @Items       [inventory].[StockSetTvp] READONLY,
    @Reason      TINYINT        = 3,
    @Note        NVARCHAR (200) = NULL,
    @AllowCreate BIT            = 0,
    @ByUserId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF EXISTS (SELECT 1 FROM @Items WHERE [OnHand] < 0 OR [OnHand] > 1000000)
        THROW 55400, N'Inventory.InvalidQuantity|Stock must be between 0 and 1,000,000.', 1;
    IF EXISTS (SELECT 1 FROM @Items WHERE [LowStockThreshold] < 0 OR [LowStockThreshold] > 100000)
        THROW 55400, N'Inventory.InvalidThreshold|The low-stock alert level must be between 0 and 100,000.', 1;
    IF @Reason NOT IN (1, 2, 3)
        THROW 55400, N'Inventory.InvalidReason|Invalid stock change reason.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM @Items i JOIN [inventory].[Stock] s WITH (UPDLOCK, HOLDLOCK) ON s.[VariantId] = i.[VariantId]
               WHERE s.[SellerId] <> @SellerId)
        THROW 55404, N'Inventory.VariantNotFound|One of the variants was not found.', 1;
    IF @AllowCreate = 0 AND EXISTS (SELECT 1 FROM @Items i WHERE NOT EXISTS (SELECT 1 FROM [inventory].[Stock] s WHERE s.[VariantId] = i.[VariantId]))
        THROW 55404, N'Inventory.VariantNotFound|One of the variants was not found.', 1;
    IF EXISTS (SELECT 1 FROM @Items i JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId] WHERE i.[OnHand] < s.[Reserved])
        THROW 55409, N'Inventory.BelowReserved|Stock cannot be set below the quantity reserved by shoppers checking out right now.', 1;

    DECLARE @Changes TABLE ([VariantId] BIGINT PRIMARY KEY, [Delta] INT, [OnHandAfter] INT, [IsNew] BIT);

    INSERT INTO @Changes ([VariantId], [Delta], [OnHandAfter], [IsNew])
    SELECT i.[VariantId], i.[OnHand] - ISNULL(s.[OnHand], 0), i.[OnHand], CASE WHEN s.[VariantId] IS NULL THEN 1 ELSE 0 END
    FROM @Items i
    LEFT JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId];

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    SELECT i.[VariantId], @SellerId, i.[OnHand], 0, ISNULL(i.[LowStockThreshold], 5), @Now, @ByUserId
    FROM @Items i
    JOIN @Changes c ON c.[VariantId] = i.[VariantId] AND c.[IsNew] = 1;

    UPDATE s
    SET [OnHand] = i.[OnHand],
        [LowStockThreshold] = ISNULL(i.[LowStockThreshold], s.[LowStockThreshold]),
        [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    JOIN @Changes c ON c.[VariantId] = i.[VariantId] AND c.[IsNew] = 0
    WHERE s.[OnHand] <> i.[OnHand] OR (i.[LowStockThreshold] IS NOT NULL AND s.[LowStockThreshold] <> i.[LowStockThreshold]);

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    SELECT c.[VariantId], c.[Delta], c.[OnHandAfter], CASE WHEN c.[IsNew] = 1 THEN 1 ELSE @Reason END,
           NULLIF(LTRIM(RTRIM(@Note)), N''), @ByUserId, @Now
    FROM @Changes c
    WHERE c.[Delta] <> 0 OR c.[IsNew] = 1;

    COMMIT;
END
GO
