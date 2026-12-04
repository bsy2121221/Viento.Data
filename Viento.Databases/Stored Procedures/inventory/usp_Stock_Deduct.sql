-- Takes units out of available stock outside checkout: the replacement units of an approved exchange
-- (Reason 4 = Order, RefType 'Exchange'). Every line or none: throws 55409 when a variant does not have enough stock.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Deduct]
    @Items    [inventory].[StockQtyTvp] READONLY,
    @RefType  VARCHAR (30),
    @RefId    BIGINT,
    @Note     NVARCHAR (200) = NULL,
    @ByUserId BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items WHERE [Qty] > 0);

    BEGIN TRAN;

    UPDATE s
    SET [OnHand] = s.[OnHand] - i.[Qty], [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE i.[Qty] > 0 AND s.[OnHand] - s.[Reserved] >= i.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|The replacement is out of stock.', 1;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [Note], [ByUserId], [At])
    SELECT i.[VariantId], -i.[Qty], s.[OnHand], 4, @RefType, @RefId, @Note, @ByUserId, @Now
    FROM @Items i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    WHERE i.[Qty] > 0;

    COMMIT;
END
GO
