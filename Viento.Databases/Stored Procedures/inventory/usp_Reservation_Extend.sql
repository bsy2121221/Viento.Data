-- Keeps a session's stock reserved for longer (the buyer has started an online payment). Never shortens it.
-- Returns the number of active reservation rows; 0 means they already expired (the caller then reserves again).
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_Extend]
    @CheckoutSessionId UNIQUEIDENTIFIER,
    @ExpiresAt         DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [inventory].[StockReservations]
    SET [ExpiresAt] = CASE WHEN [ExpiresAt] > @ExpiresAt THEN [ExpiresAt] ELSE @ExpiresAt END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [CheckoutSessionId] = @CheckoutSessionId AND [Status] = 1;

    SELECT @@ROWCOUNT AS [ActiveLines];
END
GO
