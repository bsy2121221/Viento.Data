-- Order lines and quantities packed in a new shipment (shipping.usp_Shipment_Create).
CREATE TYPE [shipping].[ShipmentItemTvp] AS TABLE
(
    [OrderItemId] BIGINT NOT NULL,
    [Qty]         INT    NOT NULL,
    PRIMARY KEY ([OrderItemId])
);
GO
