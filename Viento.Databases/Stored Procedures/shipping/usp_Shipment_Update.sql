-- Fills in provider details after booking (AWB, courier, label, pickup time). NULL parameters leave the value as it is.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Update]
    @Id                 BIGINT,
    @ProviderOrderId    VARCHAR (40)   = NULL,
    @ProviderShipmentId VARCHAR (40)   = NULL,
    @CourierName        NVARCHAR (100) = NULL,
    @Awb                VARCHAR (40)   = NULL,
    @TrackingUrl        NVARCHAR (500) = NULL,
    @LabelFileKey       NVARCHAR (400) = NULL,
    @LabelUrl           NVARCHAR (500) = NULL,
    @PickupScheduledAt  DATETIME2 (3)  = NULL,
    @MarkPolled         BIT            = 0
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [shipping].[Shipments]
    SET [ProviderOrderId] = ISNULL(@ProviderOrderId, [ProviderOrderId]),
        [ProviderShipmentId] = ISNULL(@ProviderShipmentId, [ProviderShipmentId]),
        [CourierName] = ISNULL(@CourierName, [CourierName]),
        [Awb] = ISNULL(@Awb, [Awb]),
        [TrackingUrl] = ISNULL(@TrackingUrl, [TrackingUrl]),
        [LabelFileKey] = ISNULL(@LabelFileKey, [LabelFileKey]),
        [LabelUrl] = ISNULL(@LabelUrl, [LabelUrl]),
        [PickupScheduledAt] = ISNULL(@PickupScheduledAt, [PickupScheduledAt]),
        [Status] = CASE WHEN @PickupScheduledAt IS NOT NULL AND [Status] = 1 THEN 2 ELSE [Status] END,
        [LastPolledAt] = CASE WHEN @MarkPolled = 1 THEN SYSUTCDATETIME() ELSE [LastPolledAt] END,
        [UpdatedAt] = SYSUTCDATETIME()
    WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;
END
GO
