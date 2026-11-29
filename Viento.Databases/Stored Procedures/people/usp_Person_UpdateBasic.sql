-- Updates only name and email of a person (seller onboarding "personal details"), leaving gender, date of
-- birth and other profile fields untouched.
CREATE OR ALTER PROCEDURE [people].[usp_Person_UpdateBasic]
    @PersonId  BIGINT,
    @FirstName NVARCHAR (100),
    @LastName  NVARCHAR (100) = NULL,
    @Email     NVARCHAR (256) = NULL,
    @UpdatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL
        THROW 52400, N'People.FirstNameRequired|First name is required.', 1;

    UPDATE [people].[Persons]
    SET [FirstName] = LTRIM(RTRIM(@FirstName)),
        [LastName]  = NULLIF(LTRIM(RTRIM(@LastName)), N''),
        [Email]     = NULLIF(LTRIM(RTRIM(@Email)), N''),
        [UpdatedAt] = SYSUTCDATETIME(),
        [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonId;

    IF @@ROWCOUNT = 0
        THROW 52404, N'People.PersonNotFound|Profile not found.', 1;
END
GO
