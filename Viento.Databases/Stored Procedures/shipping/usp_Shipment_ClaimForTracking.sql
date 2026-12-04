-- Aggregator shipments still on the move that have not been checked for @StaleMinutes (missed webhook fallback).
-- The returned shipments are marked as polled now, so two job runs do not check the same parcel at once.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_ClaimForTracking]
    @Provider     VARCHAR (20),
    @StaleMinutes INT = 120,
    @Top          INT = 25
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Claimed TABLE ([Id] BIGINT PRIMARY KEY);

    UPDATE s
    SET [LastPolledAt] = @Now
    OUTPUT inserted.[Id] INTO @Claimed ([Id])
    FROM [shipping].[Shipments] s
    WHERE s.[Id] IN (SELECT TOP (@Top) x.[Id]
                     FROM [shipping].[Shipments] x WITH (UPDLOCK, READPAST)
                     WHERE x.[Mode] = 1 AND x.[Provider] = @Provider AND x.[Status] IN (1, 2, 3, 4, 6, 7) AND x.[Awb] IS NOT NULL
                       AND (x.[LastPolledAt] IS NULL OR x.[LastPolledAt] < DATEADD(MINUTE, -@StaleMinutes, @Now))
                     ORDER BY x.[LastPolledAt]);

    SELECT s.[Id], s.[Provider], s.[Awb], s.[Status], s.[SellerOrderId], s.[Direction]
    FROM [shipping].[Shipments] s
    JOIN @Claimed c ON c.[Id] = s.[Id];
END
GO
