-- =============================================================================================================
-- VIENTO Phase 8 (performance): index tweak for the storefront listing / search (catalog.usp_Product_Search).
-- The listing index now also covers IsFeatured and Name, so the search no longer looks up every product row.
-- Additive and re-runnable: only rebuilds the index if the new columns are missing. No data is changed.
-- Run in SSMS on the Viento database. On a small catalogue it takes a second; the table is briefly locked.
-- =============================================================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes i
    JOIN sys.index_columns ic ON ic.[object_id] = i.[object_id] AND ic.[index_id] = i.[index_id]
    JOIN sys.columns c ON c.[object_id] = ic.[object_id] AND c.[column_id] = ic.[column_id]
    WHERE i.[object_id] = OBJECT_ID(N'[catalog].[Products]') AND i.[name] = N'IX_Products_Listing'
      AND ic.[is_included_column] = 1 AND c.[name] = N'IsFeatured')
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Products_Listing]
        ON [catalog].[Products] ([Status] ASC, [IsDeleted] ASC, [CategoryId] ASC)
        INCLUDE ([SellerId], [BrandId], [MinPrice], [MaxDiscountPercent], [AvgRating], [ApprovedAt], [IsFeatured], [Name])
        WITH (DROP_EXISTING = ON);
    PRINT 'IX_Products_Listing rebuilt with IsFeatured, Name.';
END
ELSE
    PRINT 'IX_Products_Listing already up to date.';
GO
