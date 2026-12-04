-- Creates a shipment with its lines. A seller order has at most one live forward parcel, and a return request at most
-- one live parcel per direction (a cancelled shipment, Status 9, does not count), so a double click cannot book two.
-- Returns the shipment (same columns as usp_Shipment_Get).
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Create]
    @OrderId            BIGINT,
    @SellerOrderId      BIGINT,
    @SellerId           BIGINT,
    @ReturnRequestId    BIGINT                        = NULL,
    @Direction          TINYINT,
    @Mode               TINYINT,
    @Provider           VARCHAR (20),
    @ProviderOrderId    VARCHAR (40)                  = NULL,
    @ProviderShipmentId VARCHAR (40)                  = NULL,
    @CourierId          INT                           = NULL,
    @CourierName        NVARCHAR (100)                = NULL,
    @Awb                VARCHAR (40)                  = NULL,
    @TrackingUrl        NVARCHAR (500)                = NULL,
    @LabelUrl           NVARCHAR (500)                = NULL,
    @Status             TINYINT                       = 1,
    @IsCod              BIT,
    @CodAmount          DECIMAL (12, 2),
    @DeclaredValue      DECIMAL (12, 2),
    @WeightGrams        INT,
    @LengthCm           DECIMAL (6, 1),
    @BreadthCm          DECIMAL (6, 1),
    @HeightCm           DECIMAL (6, 1),
    @FromName           NVARCHAR (150),
    @FromMobile         VARCHAR (16),
    @FromAddress        NVARCHAR (500),
    @FromCity           NVARCHAR (100),
    @FromState          NVARCHAR (100),
    @FromPincode        CHAR (6),
    @ToName             NVARCHAR (150),
    @ToMobile           VARCHAR (16),
    @ToAddress          NVARCHAR (500),
    @ToCity             NVARCHAR (100),
    @ToState            NVARCHAR (100),
    @ToPincode          CHAR (6),
    @PickupScheduledAt  DATETIME2 (3)                 = NULL,
    @Items              [shipping].[ShipmentItemTvp] READONLY,
    @ByUserId           BIGINT                        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM @Items)
        THROW 59400, N'Shipping.NoItems|The shipment has no items.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK)
               WHERE [SellerOrderId] = @SellerOrderId AND [Direction] = @Direction AND [Status] <> 9
                 AND (@Direction = 1 OR [ReturnRequestId] = @ReturnRequestId))
        THROW 59409, N'Shipping.AlreadyBooked|A shipment has already been created for this order.', 1;

    IF @Awb IS NOT NULL AND EXISTS (SELECT 1 FROM [shipping].[Shipments] WHERE [Provider] = @Provider AND [Awb] = @Awb AND [Status] <> 9)
        THROW 59409, N'Shipping.DuplicateAwb|This AWB number is already used by another parcel.', 1;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    INSERT INTO [shipping].[Shipments]
        ([OrderId], [SellerOrderId], [SellerId], [ReturnRequestId], [Direction], [Mode], [Provider], [ProviderOrderId], [ProviderShipmentId],
         [CourierId], [CourierName], [Awb], [TrackingUrl], [LabelUrl], [Status], [IsCod], [CodAmount], [DeclaredValue], [WeightGrams],
         [LengthCm], [BreadthCm], [HeightCm], [FromName], [FromMobile], [FromAddress], [FromCity], [FromState], [FromPincode], [ToName],
         [ToMobile], [ToAddress], [ToCity], [ToState], [ToPincode], [PickupScheduledAt], [LastEventAt], [CreatedBy], [CreatedAt])
    VALUES
        (@OrderId, @SellerOrderId, @SellerId, @ReturnRequestId, @Direction, @Mode, @Provider, @ProviderOrderId, @ProviderShipmentId,
         @CourierId, @CourierName, @Awb, @TrackingUrl, @LabelUrl, @Status, @IsCod, @CodAmount, @DeclaredValue, @WeightGrams,
         @LengthCm, @BreadthCm, @HeightCm, @FromName, @FromMobile, @FromAddress, @FromCity, @FromState, @FromPincode, @ToName,
         @ToMobile, @ToAddress, @ToCity, @ToState, @ToPincode, @PickupScheduledAt, @Now, @ByUserId, @Now);

    DECLARE @Id BIGINT = SCOPE_IDENTITY();

    INSERT INTO [shipping].[ShipmentItems] ([ShipmentId], [OrderItemId], [Qty])
    SELECT @Id, [OrderItemId], [Qty] FROM @Items;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@Id, @Status, N'CREATED',
            CASE @Direction WHEN 1 THEN N'Shipment created' WHEN 2 THEN N'Return pickup booked' ELSE N'Replacement shipment created' END
            + CASE WHEN @Awb IS NULL THEN N'' ELSE N' (AWB ' + @Awb + N')' END,
            @Now, CASE WHEN @Mode = 2 THEN 3 ELSE 5 END, 'created');

    COMMIT;

    EXEC [shipping].[usp_Shipment_Get] @Id = @Id;
END
GO
