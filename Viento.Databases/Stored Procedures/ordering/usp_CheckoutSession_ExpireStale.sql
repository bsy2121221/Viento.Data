-- Background job: marks open or payment-pending sessions past ExpiresAt as Expired. (Their stock reservations are
-- released by inventory.usp_Reservation_ExpireStale.) A payment that arrives later can still place the order if the
-- stock is still there (see usp_Order_Place @AllowClosedSession). Returns how many sessions expired.
CREATE OR ALTER PROCEDURE [ordering].[usp_CheckoutSession_ExpireStale]
    @BatchSize INT = 500
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE TOP (@BatchSize) [ordering].[CheckoutSessions] WITH (READPAST)
    SET [Status] = 4, [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Status] IN (1, 2) AND [ExpiresAt] < SYSUTCDATETIME();

    SELECT @@ROWCOUNT AS [ExpiredCount];
END
GO
