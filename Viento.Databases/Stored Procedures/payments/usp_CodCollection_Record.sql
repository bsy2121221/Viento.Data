-- Records the cash collected on delivery of a cash-on-delivery parcel. Once per seller order (a repeat does nothing).
CREATE OR ALTER PROCEDURE [payments].[usp_CodCollection_Record]
    @SellerOrderId BIGINT,
    @OrderId       BIGINT,
    @Amount        DECIMAL (12, 2),
    @CollectedAt   DATETIME2 (3)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [payments].[CodCollections] WITH (UPDLOCK, HOLDLOCK) WHERE [SellerOrderId] = @SellerOrderId)
        INSERT INTO [payments].[CodCollections] ([SellerOrderId], [OrderId], [Amount], [CollectedAt])
        VALUES (@SellerOrderId, @OrderId, @Amount, @CollectedAt);
END
GO
