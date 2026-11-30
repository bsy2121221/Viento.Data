-- Turns a checkout session's reservation into a sale when the order is placed: on-hand and reserved stock both go
-- down by the ordered quantity, and a movement (Reason 4 = Order, RefType 'Order') is recorded per variant.
-- A line whose reservation already expired (e.g. a slow online payment) is taken straight from available stock
-- if there is enough; otherwise the whole call fails with 55409 and nothing changes.
-- Run it in the same transaction as ordering.usp_Order_Place, and only when the order is new.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Commit]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @Items             [inventory].[StockQtyTvp] READONLY,
    @OrderId           BIGINT,
    @ByUserId          BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Lines INT = (SELECT COUNT(*) FROM @Items);

    IF @Lines = 0
        THROW 55400, N'Inventory.NothingToCommit|The order has no items.', 1;

    BEGIN TRAN;

    -- Active reservations of this session, per variant (locked).
    DECLARE @Held TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT);
    INSERT INTO @Held ([VariantId], [Qty])
    SELECT r.[VariantId], r.[Qty]
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, ROWLOCK)
    WHERE r.[CheckoutSessionId] = @CheckoutSessionId AND r.[Status] = 1;

    -- Lines covered by the reservation: deduct from on-hand and from reserved.
    -- Lines not (fully) covered: the uncovered part must still be available.
    DECLARE @Plan TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT, [HeldQty] INT, [ReleaseQty] INT);
    INSERT INTO @Plan ([VariantId], [Qty], [HeldQty], [ReleaseQty])
    SELECT i.[VariantId], i.[Qty],
           CASE WHEN ISNULL(h.[Qty], 0) >= i.[Qty] THEN i.[Qty] ELSE ISNULL(h.[Qty], 0) END,
           ISNULL(h.[Qty], 0)
    FROM @Items i
    LEFT JOIN @Held h ON h.[VariantId] = i.[VariantId];

    -- Reserved stock is released in full (ReleaseQty) and the ordered quantity is taken from on-hand.
    UPDATE s
    SET [OnHand] = s.[OnHand] - p.[Qty],
        [Reserved] = s.[Reserved] - p.[ReleaseQty],
        [UpdatedAt] = @Now,
        [UpdatedBy] = @ByUserId
    FROM [inventory].[Stock] s WITH (UPDLOCK, ROWLOCK)
    JOIN @Plan p ON p.[VariantId] = s.[VariantId]
    WHERE s.[Reserved] >= p.[ReleaseQty]
      AND (s.[OnHand] - s.[Reserved]) + p.[ReleaseQty] >= p.[Qty];

    IF @@ROWCOUNT <> @Lines
        THROW 55409, N'Inventory.InsufficientStock|Sorry, one of the items sold out before the order could be placed.', 1;

    -- Reservations for variants no longer in the order are simply released (already counted in ReleaseQty only for
    -- ordered variants), so release the rest separately.
    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= h.[Qty] THEN s.[Reserved] - h.[Qty] ELSE 0 END, [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN @Held h ON h.[VariantId] = s.[VariantId]
    WHERE NOT EXISTS (SELECT 1 FROM @Items i WHERE i.[VariantId] = h.[VariantId]);

    UPDATE [inventory].[StockReservations]
    SET [Status] = 2, [UpdatedAt] = @Now
    WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] = 1;

    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [RefType], [RefId], [ByUserId], [At])
    SELECT p.[VariantId], -p.[Qty], s.[OnHand], 4, 'Order', @OrderId, @ByUserId, @Now
    FROM @Plan p
    JOIN [inventory].[Stock] s ON s.[VariantId] = p.[VariantId];

    COMMIT;
END
GO
