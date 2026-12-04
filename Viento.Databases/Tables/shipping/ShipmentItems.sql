-- (link) The order lines and quantities packed in a shipment.
CREATE TABLE [shipping].[ShipmentItems]
(
    [ShipmentId]  BIGINT NOT NULL,
    [OrderItemId] BIGINT NOT NULL,
    [Qty]         INT    NOT NULL,
    CONSTRAINT [PK_ShipmentItems] PRIMARY KEY CLUSTERED ([ShipmentId] ASC, [OrderItemId] ASC),
    CONSTRAINT [FK_ShipmentItems_Shipments] FOREIGN KEY ([ShipmentId]) REFERENCES [shipping].[Shipments] ([Id]),
    CONSTRAINT [CK_ShipmentItems_Qty] CHECK ([Qty] > 0)
);
GO
