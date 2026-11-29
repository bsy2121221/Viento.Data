CREATE OR ALTER PROCEDURE [people].[usp_Country_List]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [IsoCode], [Name], [PhoneCode]
    FROM [people].[Countries]
    WHERE [IsActive] = 1
    ORDER BY [Name];
END
GO
