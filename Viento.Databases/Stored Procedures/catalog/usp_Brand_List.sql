-- Brands by name. @IncludeInactive = 0 for the seller form and storefront. At most 500 rows (use @Search for more).
CREATE OR ALTER PROCEDURE [catalog].[usp_Brand_List]
    @IncludeInactive BIT            = 0,
    @Search          NVARCHAR (100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (210) = NULL;
    SET @Search = NULLIF(LTRIM(RTRIM(@Search)), N'');
    IF @Search IS NOT NULL
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(@Search, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (500)
        b.[Id], b.[Name], b.[Slug], b.[LogoUrl], b.[IsActive], b.[UpdatedAt], b.[RowVer],
        (SELECT COUNT(*) FROM [catalog].[Products] p WHERE p.[BrandId] = b.[Id] AND p.[IsDeleted] = 0) AS [ProductCount]
    FROM [catalog].[Brands] b
    WHERE (@IncludeInactive = 1 OR b.[IsActive] = 1)
      AND (@Like IS NULL OR b.[Name] LIKE @Like)
    ORDER BY b.[Name];
END
GO
