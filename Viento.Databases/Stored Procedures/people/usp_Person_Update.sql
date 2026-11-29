-- Updates profile details. @RowVer (optional) protects against overwriting a change made in another tab.
CREATE OR ALTER PROCEDURE [people].[usp_Person_Update]
    @PersonId        BIGINT,
    @FirstName       NVARCHAR (100),
    @LastName        NVARCHAR (100) = NULL,
    @Gender          TINYINT        = NULL,
    @DateOfBirth     DATE           = NULL,
    @Email           NVARCHAR (256) = NULL,
    @AlternateMobile VARCHAR (16)   = NULL,
    @RowVer          BINARY (8)     = NULL,
    @UpdatedBy       BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF NULLIF(LTRIM(RTRIM(@FirstName)), N'') IS NULL
        THROW 52400, N'People.FirstNameRequired|First name is required.', 1;

    IF @DateOfBirth IS NOT NULL AND (@DateOfBirth > DATEADD(YEAR, -13, CAST(SYSUTCDATETIME() AS DATE)) OR @DateOfBirth < '1900-01-01')
        THROW 52400, N'People.InvalidDateOfBirth|Enter a valid date of birth (you must be at least 13).', 1;

    UPDATE [people].[Persons]
    SET [FirstName]       = LTRIM(RTRIM(@FirstName)),
        [LastName]        = NULLIF(LTRIM(RTRIM(@LastName)), N''),
        [Gender]          = @Gender,
        [DateOfBirth]     = @DateOfBirth,
        [Email]           = NULLIF(LTRIM(RTRIM(@Email)), N''),
        [AlternateMobile] = NULLIF(@AlternateMobile, ''),
        [UpdatedAt]       = SYSUTCDATETIME(),
        [UpdatedBy]       = @UpdatedBy
    WHERE [Id] = @PersonId
      AND (@RowVer IS NULL OR [RowVer] = @RowVer);

    IF @@ROWCOUNT = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [people].[Persons] WHERE [Id] = @PersonId)
            THROW 52404, N'People.PersonNotFound|Profile not found.', 1;
        THROW 52409, N'People.Concurrency|Your profile was changed elsewhere. Reload and try again.', 1;
    END

    EXEC [people].[usp_Person_GetById] @PersonId = @PersonId;
END
GO
