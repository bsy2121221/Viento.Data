-- One shipment by id, or by provider + AWB (tracking webhooks). Results: 1 shipment, 2 its lines.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Get]
    @Id       BIGINT       = NULL,
    @Provider VARCHAR (20) = NULL,
    @Awb      VARCHAR (40) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ShipmentId BIGINT = ISNULL(@Id,
        (SELECT TOP (1) [Id] FROM [shipping].[Shipments]
         WHERE [Provider] = @Provider AND [Awb] = @Awb
         ORDER BY CASE WHEN [Status] = 9 THEN 1 ELSE 0 END, [Id] DESC));

    SELECT s.[Id], s.[OrderId], s.[SellerOrderId], s.[SellerId], s.[ReturnRequestId], s.[Direction], s.[Mode], s.[Provider],
           s.[ProviderOrderId], s.[ProviderShipmentId], s.[CourierId], s.[CourierName], s.[Awb], s.[TrackingUrl], s.[LabelFileKey],
           s.[LabelUrl], s.[Status], s.[IsCod], s.[CodAmount], s.[DeclaredValue], s.[WeightGrams], s.[LengthCm], s.[BreadthCm],
           s.[HeightCm], s.[FromName], s.[FromMobile], s.[FromAddress], s.[FromCity], s.[FromState], s.[FromPincode], s.[ToName],
           s.[ToMobile], s.[ToAddress], s.[ToCity], s.[ToState], s.[ToPincode], s.[PickupScheduledAt], s.[PickedUpAt], s.[DeliveredAt],
           s.[CancelledAt], s.[LastEventAt], s.[CreatedAt]
    FROM [shipping].[Shipments] s
    WHERE s.[Id] = @ShipmentId;

    SELECT [OrderItemId], [Qty]
    FROM [shipping].[ShipmentItems]
    WHERE [ShipmentId] = @ShipmentId
    ORDER BY [OrderItemId];
END
GO
