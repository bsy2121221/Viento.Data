-- One settlement (by @Id or @SettlementNumber) with its ledger entries and, per seller order, the posted breakdown.
-- @SellerId restricts the read to that seller (seller panel). Result sets: 1) the settlement, 2) its entries,
-- 3) the seller order postings it pays. Reads sellers.Sellers for the store name (display read).
CREATE OR ALTER PROCEDURE [finance].[usp_Settlement_Get]
    @Id               BIGINT      = NULL,
    @SettlementNumber VARCHAR (12) = NULL,
    @SellerId         BIGINT      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @Id IS NULL
        SELECT @Id = [Id] FROM [finance].[Settlements] WHERE [SettlementNumber] = @SettlementNumber;

    SELECT st.[Id], st.[SettlementNumber], st.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], st.[PeriodFrom], st.[PeriodTo],
           st.[EntryCount], st.[OrderCount], st.[Gross], st.[Deductions], st.[NetAmount], st.[Status], st.[BankHolderName],
           st.[BankAccountLast4], st.[BankIfsc], st.[BankName], st.[UtrNumber], st.[PaidAt], st.[Note], st.[CreatedAt],
           st.[UpdatedAt], st.[RowVer]
    FROM [finance].[Settlements] st
    JOIN [sellers].[Sellers] s ON s.[Id] = st.[SellerId]
    WHERE st.[Id] = @Id AND (@SellerId IS NULL OR st.[SellerId] = @SellerId);

    SELECT l.[Id], l.[SellerId], l.[EntryType], l.[Amount], l.[Description], l.[RefType], l.[RefId], l.[SellerOrderId],
           l.[OrderNumber], l.[SubOrderNumber], l.[AvailableOn], l.[SettlementId], l.[CreatedAt]
    FROM [finance].[SellerLedger] l
    JOIN [finance].[Settlements] st ON st.[Id] = l.[SettlementId]
    WHERE l.[SettlementId] = @Id AND (@SellerId IS NULL OR st.[SellerId] = @SellerId)
    ORDER BY l.[SubOrderNumber], l.[EntryType], l.[Id];

    SELECT p.[SellerOrderId], p.[OrderNumber], p.[SubOrderNumber], p.[PlacedAt], p.[DeliveredAt], p.[ReturnWindowEndAt],
           p.[SaleAmount], p.[RefundAmount], p.[TaxableValue], p.[Commission], p.[CommissionGst], p.[Tcs], p.[ShippingCredit],
           p.[NetAmount], p.[PostedAt]
    FROM [finance].[SellerOrderPostings] p
    JOIN [finance].[Settlements] st ON st.[Id] = @Id AND st.[SellerId] = p.[SellerId]
    WHERE (@SellerId IS NULL OR st.[SellerId] = @SellerId)
      AND p.[SellerOrderId] IN (SELECT l.[SellerOrderId] FROM [finance].[SellerLedger] l WHERE l.[SettlementId] = @Id AND l.[SellerOrderId] IS NOT NULL)
    ORDER BY p.[DeliveredAt], p.[SellerOrderId];
END
GO
