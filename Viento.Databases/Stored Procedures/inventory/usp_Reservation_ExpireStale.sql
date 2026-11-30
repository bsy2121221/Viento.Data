-- Background job (every minute): releases reservations whose ExpiresAt has passed, so abandoned checkouts do not
-- hold stock. Processes up to @BatchSize rows per call and returns how many were expired.
CREATE OR ALTER PROCEDURE [inventory].[usp_Reservation_ExpireStale]
    @BatchSize INT = 500
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Expired TABLE ([Id] BIGINT PRIMARY KEY, [VariantId] BIGINT, [Qty] INT);

    BEGIN TRAN;

    UPDATE TOP (@BatchSize) r
    SET [Status] = 4, [UpdatedAt] = @Now
    OUTPUT inserted.[Id], inserted.[VariantId], inserted.[Qty] INTO @Expired ([Id], [VariantId], [Qty])
    FROM [inventory].[StockReservations] r WITH (UPDLOCK, READPAST)
    WHERE r.[Status] = 1 AND r.[ExpiresAt] < @Now;

    UPDATE s
    SET [Reserved] = CASE WHEN s.[Reserved] >= x.[Qty] THEN s.[Reserved] - x.[Qty] ELSE 0 END,
        [UpdatedAt] = @Now
    FROM [inventory].[Stock] s
    JOIN (SELECT [VariantId], SUM([Qty]) AS [Qty] FROM @Expired GROUP BY [VariantId]) x ON x.[VariantId] = s.[VariantId];

    COMMIT;

    SELECT COUNT(*) AS [ExpiredCount] FROM @Expired;
END
GO
