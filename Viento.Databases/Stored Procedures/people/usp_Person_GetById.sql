CREATE OR ALTER PROCEDURE [people].[usp_Person_GetById]
    @PersonId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [FirstName], [LastName], [Gender], [DateOfBirth], [ProfileImageUrl], [Email], [AlternateMobile],
           [CreatedAt], [UpdatedAt], [RowVer]
    FROM [people].[Persons]
    WHERE [Id] = @PersonId;
END
GO
