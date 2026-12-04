-- Records a tracking scan and moves the shipment status. A scan with a DedupKey already stored for the shipment is
-- ignored (IsNew = 0), so replayed webhooks and repeated polls are harmless.
-- Status rules: Delivered (5), RtoDelivered (8) and Cancelled (9) are final. Once in RTO (7) only RtoDelivered moves it.
-- DeliveryFailed (6), RTO (7, 8) are accepted from any open status; otherwise the status only moves forward
-- (after a failed attempt any status is accepted, e.g. out for delivery again).
-- Result: IsNew, FromStatus, ToStatus and the shipment keys the API needs to update the order.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_AddEvent]
    @ShipmentId     BIGINT,
    @Status         TINYINT        = NULL,
    @ProviderStatus NVARCHAR (100) = NULL,
    @Location       NVARCHAR (150) = NULL,
    @Description    NVARCHAR (300) = NULL,
    @EventAt        DATETIME2 (3),
    @Source         TINYINT,
    @DedupKey       VARCHAR (100)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Current TINYINT;

    BEGIN TRAN;

    SELECT @Current = [Status] FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @ShipmentId;
    IF @Current IS NULL
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;

    IF @DedupKey IS NOT NULL AND EXISTS (SELECT 1 FROM [shipping].[ShipmentTrackingEvents] WHERE [ShipmentId] = @ShipmentId AND [DedupKey] = @DedupKey)
    BEGIN
        COMMIT;
        SELECT CAST(0 AS BIT) AS [IsNew], @Current AS [FromStatus], @Current AS [ToStatus], s.[Id] AS [ShipmentId], s.[OrderId],
               s.[SellerOrderId], s.[ReturnRequestId], s.[Direction], s.[Mode]
        FROM [shipping].[Shipments] s WHERE s.[Id] = @ShipmentId;
        RETURN;
    END

    DECLARE @New TINYINT = CASE
        WHEN @Status IS NULL OR @Current IN (5, 8, 9) THEN @Current
        WHEN @Current = 7 THEN CASE WHEN @Status = 8 THEN 8 ELSE 7 END
        WHEN @Status IN (6, 7, 8) THEN @Status
        WHEN @Current = 6 OR @Status > @Current THEN @Status
        ELSE @Current END;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Location], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@ShipmentId, @Status, @ProviderStatus, @Location, @Description, @EventAt, @Source, @DedupKey);

    UPDATE [shipping].[Shipments]
    SET [Status] = @New,
        [PickedUpAt] = CASE WHEN @New IN (3, 4, 5) AND [PickedUpAt] IS NULL THEN @EventAt ELSE [PickedUpAt] END,
        [DeliveredAt] = CASE WHEN @New = 5 AND [DeliveredAt] IS NULL THEN @EventAt ELSE [DeliveredAt] END,
        [LastEventAt] = CASE WHEN [LastEventAt] IS NULL OR @EventAt > [LastEventAt] THEN @EventAt ELSE [LastEventAt] END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @ShipmentId;

    COMMIT;

    SELECT CAST(1 AS BIT) AS [IsNew], @Current AS [FromStatus], @New AS [ToStatus], s.[Id] AS [ShipmentId], s.[OrderId],
           s.[SellerOrderId], s.[ReturnRequestId], s.[Direction], s.[Mode]
    FROM [shipping].[Shipments] s WHERE s.[Id] = @ShipmentId;
END
GO
