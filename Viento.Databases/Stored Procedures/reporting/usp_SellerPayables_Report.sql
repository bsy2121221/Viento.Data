-- Per seller, the seller orders posted to the ledger in [@From, @To) (UTC): sales, refunds, net taxable value, commission,
-- GST on commission, TCS and net payable. The TCS columns (with the seller's GSTIN and state) are the input for the
-- marketplace's monthly GSTR-8 return. Totals in result 2.
CREATE OR ALTER PROCEDURE [reporting].[usp_SellerPayables_Report]
    @From     DATETIME2 (3),
    @To       DATETIME2 (3),
    @SellerId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[SellerId], s.[SellerCode], s.[StoreName] AS [SellerName], bd.[LegalName], bd.[Gstin], LEFT(bd.[Gstin], 2) AS [GstStateCode],
           COUNT(*) AS [Orders], SUM(p.[SaleAmount]) AS [Sales], SUM(p.[RefundAmount]) AS [Refunds],
           SUM(p.[SaleAmount] - p.[RefundAmount]) AS [NetSales], SUM(p.[TaxableValue]) AS [TaxableValue],
           SUM(p.[Commission]) AS [Commission], SUM(p.[CommissionGst]) AS [CommissionGst], SUM(p.[Tcs]) AS [Tcs],
           SUM(p.[ShippingCredit]) AS [ShippingCredit], SUM(p.[NetAmount]) AS [NetPayable]
    FROM [finance].[SellerOrderPostings] p
    JOIN [sellers].[Sellers] s ON s.[Id] = p.[SellerId]
    LEFT JOIN [sellers].[SellerBusinessDetails] bd ON bd.[SellerId] = p.[SellerId]
    WHERE p.[PostedAt] >= @From AND p.[PostedAt] < @To
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId)
    GROUP BY p.[SellerId], s.[SellerCode], s.[StoreName], bd.[LegalName], bd.[Gstin]
    ORDER BY SUM(p.[SaleAmount]) DESC, p.[SellerId];

    SELECT COUNT(*) AS [Orders], ISNULL(SUM(p.[SaleAmount]), 0) AS [Sales], ISNULL(SUM(p.[RefundAmount]), 0) AS [Refunds],
           ISNULL(SUM(p.[SaleAmount] - p.[RefundAmount]), 0) AS [NetSales], ISNULL(SUM(p.[TaxableValue]), 0) AS [TaxableValue],
           ISNULL(SUM(p.[Commission]), 0) AS [Commission], ISNULL(SUM(p.[CommissionGst]), 0) AS [CommissionGst],
           ISNULL(SUM(p.[Tcs]), 0) AS [Tcs], ISNULL(SUM(p.[ShippingCredit]), 0) AS [ShippingCredit],
           ISNULL(SUM(p.[NetAmount]), 0) AS [NetPayable]
    FROM [finance].[SellerOrderPostings] p
    WHERE p.[PostedAt] >= @From AND p.[PostedAt] < @To
      AND (@SellerId IS NULL OR p.[SellerId] = @SellerId);
END
GO
