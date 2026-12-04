-- Cancels a shipment that has not been picked up yet (Created or PickupScheduled). Already cancelled: no change.
CREATE OR ALTER PROCEDURE [shipping].[usp_Shipment_Cancel]
    @Id     BIGINT,
    @Reason NVARCHAR (300) = NULL,
    @Source TINYINT        = 3
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Current TINYINT, @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    SELECT @Current = [Status] FROM [shipping].[Shipments] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @Id;
    IF @Current IS NULL
        THROW 59404, N'Shipping.ShipmentNotFound|Shipment not found.', 1;
    IF @Current = 9
    BEGIN
        COMMIT;
        RETURN;
    END
    IF @Current NOT IN (1, 2)
        THROW 59409, N'Shipping.AlreadyPickedUp|The courier has already picked up this parcel, so it cannot be cancelled.', 1;

    UPDATE [shipping].[Shipments] SET [Status] = 9, [CancelledAt] = @Now, [UpdatedAt] = @Now WHERE [Id] = @Id;

    INSERT INTO [shipping].[ShipmentTrackingEvents] ([ShipmentId], [Status], [ProviderStatus], [Description], [EventAt], [Source], [DedupKey])
    VALUES (@Id, 9, N'CANCELLED', LEFT(N'Shipment cancelled' + CASE WHEN @Reason IS NULL THEN N'' ELSE N': ' + @Reason END, 300), @Now, @Source, 'cancelled');

    COMMIT;
END
GO
