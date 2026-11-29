-- Creates a person (all details optional, so an empty profile can be created at first sign-in).
CREATE OR ALTER PROCEDURE [people].[usp_Person_Create]
    @FirstName NVARCHAR (100) = NULL,
    @LastName  NVARCHAR (100) = NULL,
    @Email     NVARCHAR (256) = NULL,
    @CreatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [people].[Persons] ([FirstName], [LastName], [Email], [CreatedBy])
    VALUES (NULLIF(LTRIM(RTRIM(@FirstName)), N''), NULLIF(LTRIM(RTRIM(@LastName)), N''), NULLIF(LTRIM(RTRIM(@Email)), N''), @CreatedBy);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [PersonId];
END
GO
