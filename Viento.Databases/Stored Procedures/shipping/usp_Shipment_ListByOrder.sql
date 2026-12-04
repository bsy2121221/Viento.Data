-- The shipments of an order (optionally one seller's, or one return request's) with their tracking scans.
-- Results: 1 shipments, 2 tracking events (oldest first).
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_ListByOrder]
    @OrderId         BIGINT = NULL,
    @SellerId        BIGINT = NULL,
    @ReturnRequestId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Ids TABLE ([Id] BIGINT PRIMARY KEY);
    INSERT INTO @Ids ([Id])
    SELECT s.[Id]
    FROM [shipping].[Shipments] s
    WHERE (@OrderId IS NULL OR s.[OrderId] = @OrderId)
      AND (@SellerId IS NULL OR s.[SellerId] = @SellerId)
      AND (@ReturnRequestId IS NULL OR s.[ReturnRequestId] = @ReturnRequestId)
      AND (@OrderId IS NOT NULL OR @ReturnRequestId IS NOT NULL);

    SELECT s.[Id], s.[OrderId], s.[SellerOrderId], s.[SellerId], s.[ReturnRequestId], s.[Direction], s.[Mode], s.[Provider],
           s.[ProviderOrderId], s.[ProviderShipmentId], s.[CourierId], s.[CourierName], s.[Awb], s.[TrackingUrl], s.[LabelFileKey],
           s.[LabelUrl], s.[Status], s.[IsCod], s.[CodAmount], s.[DeclaredValue], s.[WeightGrams], s.[LengthCm], s.[BreadthCm],
           s.[HeightCm], s.[FromName], s.[FromMobile], s.[FromAddress], s.[FromCity], s.[FromState], s.[FromPincode], s.[ToName],
           s.[ToMobile], s.[ToAddress], s.[ToCity], s.[ToState], s.[ToPincode], s.[PickupScheduledAt], s.[PickedUpAt], s.[DeliveredAt],
           s.[CancelledAt], s.[LastEventAt], s.[CreatedAt]
    FROM [shipping].[Shipments] s
    JOIN @Ids i ON i.[Id] = s.[Id]
    ORDER BY s.[Id];

    SELECT e.[ShipmentId], e.[Status], e.[ProviderStatus], e.[Location], e.[Description], e.[EventAt], e.[Source]
    FROM [shipping].[ShipmentTrackingEvents] e
    JOIN @Ids i ON i.[Id] = e.[ShipmentId]
    ORDER BY e.[ShipmentId], e.[EventAt], e.[Id];
END
GO
