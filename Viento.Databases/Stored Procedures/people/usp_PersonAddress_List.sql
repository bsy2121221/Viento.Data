-- A person's address book, default first. @PersonAddressId filters to one entry (used by Get).
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_List]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        pa.[Id], pa.[Label], pa.[ContactName], pa.[ContactMobile], pa.[IsDefault],
        a.[Line1], a.[Line2], a.[Landmark], a.[City], a.[StateId], s.[Name] AS [StateName], s.[Code] AS [StateCode],
        a.[Pincode], c.[IsoCode] AS [CountryCode],
        pa.[CreatedAt], pa.[UpdatedAt], pa.[RowVer]
    FROM [people].[PersonAddresses] pa
    JOIN [people].[Addresses] a ON a.[Id] = pa.[AddressId]
    JOIN [people].[States] s ON s.[Id] = a.[StateId]
    JOIN [people].[Countries] c ON c.[Id] = a.[CountryId]
    WHERE pa.[PersonId] = @PersonId
      AND pa.[IsDeleted] = 0
      AND (@PersonAddressId IS NULL OR pa.[Id] = @PersonAddressId)
    ORDER BY pa.[IsDefault] DESC, ISNULL(pa.[UpdatedAt], pa.[CreatedAt]) DESC;
END
GO
