-- States of a country (India when @CountryId is NULL).
CREATE OR ALTER PROCEDURE [people].[usp_State_List]
    @CountryId SMALLINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @CountryId = ISNULL(@CountryId, (SELECT [Id] FROM [people].[Countries] WHERE [IsoCode] = 'IN'));

    SELECT [Id], [CountryId], [Code], [Name], [GstStateCode], [IsUnionTerritory]
    FROM [people].[States]
    WHERE [CountryId] = @CountryId AND [IsActive] = 1
    ORDER BY [Name];
END
GO
