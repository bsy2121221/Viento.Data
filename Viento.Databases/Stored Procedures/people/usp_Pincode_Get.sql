-- PIN code lookup for address auto-fill. Returns no row if the PIN is not in the master.
CREATE OR ALTER PROCEDURE [people].[usp_Pincode_Get]
    @Pincode CHAR (6)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.[Pincode], p.[City], p.[District], p.[StateId], s.[Name] AS [StateName], s.[Code] AS [StateCode],
           p.[IsServiceable], p.[IsCodAvailable]
    FROM [people].[Pincodes] p
    JOIN [people].[States] s ON s.[Id] = p.[StateId]
    WHERE p.[Pincode] = @Pincode;
END
GO
