-- Commission rules for the admin screen and for the commission calculator (@ActiveOnly = 1: every active rule, the
-- API picks the one in force on the order date). Filters: @Scope, @SellerId, @CategoryId.
-- Reads catalog.Categories and sellers.Sellers for the names (display read, see README).
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_List]
    @ActiveOnly BIT     = 0,
    @Scope      TINYINT = NULL,
    @SellerId   BIGINT  = NULL,
    @CategoryId INT     = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT r.[Id], r.[Scope], r.[CategoryId], c.[Name] AS [CategoryName], r.[SellerId], s.[StoreName] AS [SellerName],
           s.[SellerCode], r.[Percent], r.[FixedFee], r.[EffectiveFrom], r.[EffectiveTo], r.[IsActive], r.[Note],
           r.[CreatedAt], r.[UpdatedAt], r.[RowVer]
    FROM [finance].[CommissionRules] r
    LEFT JOIN [catalog].[Categories] c ON c.[Id] = r.[CategoryId]
    LEFT JOIN [sellers].[Sellers] s ON s.[Id] = r.[SellerId]
    WHERE (@ActiveOnly = 0 OR r.[IsActive] = 1)
      AND (@Scope IS NULL OR r.[Scope] = @Scope)
      AND (@SellerId IS NULL OR r.[SellerId] = @SellerId)
      AND (@CategoryId IS NULL OR r.[CategoryId] = @CategoryId)
    ORDER BY r.[Scope], s.[StoreName], c.[Name], r.[EffectiveFrom] DESC, r.[Id] DESC;
END
GO
