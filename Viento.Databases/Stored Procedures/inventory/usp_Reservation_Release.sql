-- Gives back the stock held by a checkout session (the buyer started a new checkout or the session was cancelled).
-- Only active reservations are released; calling it twice is harmless.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Release]
    @CheckoutSessionId UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Released TABLE ([VariantId] BIGINT PRIMARY KEY, [Qty] INT);

    BEGIN TRAN;

    UPDATE r
    SET [Status] = 3, [UpdatedAt] = @Now
    OUTPUT inserted.[VariantId], inserted.[Qty] INTO @Released ([VariantId], [Qty])
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, ROWLOCK)
    WHERE r.[CheckoutSessionId] = @CheckoutSessionId AND r.[Status] = 1;

    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= x.[Qty] THEN s.[Reserved] - x.[Qty] ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN @Released x ON x.[VariantId] = s.[VariantId];

    COMMIT;
END
GO
