-- Puts sold units back on hand: cancelled order lines (Reason 5 = Cancellation), returned or RTO parcels received
-- back by the seller (Reason 6 = Return). One movement per variant. Variants without a stock row are skipped.
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Restock]
    @Items    [inventory].[StockQtyTvp] READONLY,
    @Reason   TINYINT,
    @RefType  VARCHAR (30),
    @RefId    BIGINT,
    @Note     NVARCHAR (200) = NULL,
    @ByUserId BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Reason NOT IN (5, 6)
        THROW 55400, N'Inventory.InvalidReason|Restock reason must be cancellation or return.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE s
    SET [OnHand] = s.[OnHand] + i.[Qty], [UpdatedAt] = @Now, [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE i.[Qty] > 0;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [Note], [ByUserId], [At])
    SELECT i.[VariantId], i.[Qty], s.[OnHand], @Reason, @RefType, @RefId, @Note, @ByUserId, @Now
    FROM @Items i
    JOIN [inventory].[Stock] s ON s.[VariantId] = i.[VariantId]
    WHERE i.[Qty] > 0;

    COMMIT;
END
GO
