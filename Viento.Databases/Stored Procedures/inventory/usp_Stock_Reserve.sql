-- Reserves stock for a checkout session: all lines or none.
-- Each Stock row is changed with a single UPDATE ... WHERE OnHand - Reserved >= Qty under an update lock, so two
-- buyers checking out the last unit at the same moment cannot both get it: the second UPDATE re-reads the row after
-- the first commits and no longer matches. If any line cannot be reserved, nothing is reserved (THROW rolls back).
-- Calling it again while the session's reservation is active is rejected; after it expired or was released it is
-- reserved again (the old rows are replaced).
CREATE OR ALTER PROCEDURE [inventory].[usp_Stock_Reserve]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @Items             [inventory].[StockQtyTvp] READONLY,
    @ExpiresAt         DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items);

    IF @Lines = 0
        THROW 55400, N'Inventory.NothingToReserve|There is nothing to reserve.', 1;
    IF EXISTS (SELECT 1 FROM @Items WHERE [Qty] <= 0)
        THROW 55400, N'Inventory.InvalidQuantity|Quantities must be at least 1.', 1;
    IF @ExpiresAt <= @Now
        THROW 55400, N'Inventory.InvalidExpiry|The reservation must expire in the future.', 1;
    IF EXISTS (SELECT 1 FROM [inventory].[StockReservations] WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] IN (1, 2))
        THROW 55409, N'Inventory.AlreadyReserved|Stock is already reserved for this checkout.', 1;

    BEGIN TRAN;

    -- Reserving again after the session's reservation expired (slow online payment): replace the old rows.
    DELETE FROM [inventory].[StockReservations] WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] IN (3, 4);

    UPDATE s
    SET [Reserved] = s.[Reserved] + i.[Qty],
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Items i ON i.[VariantId] = s.[VariantId]
    WHERE s.[OnHand] - s.[Reserved] >= i.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|Sorry, one of the items in your cart just sold out or has fewer units left. Please review your cart.', 1;

    INSERT INTO [inventory].[StockReservations] ([VariantId], [Qty], [CheckoutSessionId], [ExpiresAt], [Status], [CreatedAt])
    SELECT i.[VariantId], i.[Qty], @CheckoutSessionId, @ExpiresAt, 1, @Now
    FROM @Items i;

    COMMIT;
END
GO
