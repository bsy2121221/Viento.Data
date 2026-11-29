-- Adds an address to a person's address book. The first address always becomes the default.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Create]
    @PersonId      BIGINT,
    @Label         TINYINT,
    @ContactName   NVARCHAR (150),
    @ContactMobile VARCHAR (16),
    @Line1         NVARCHAR (200),
    @Line2         NVARCHAR (200) = NULL,
    @Landmark      NVARCHAR (100) = NULL,
    @City          NVARCHAR (100),
    @StateId       INT,
    @Pincode       CHAR (6),
    @IsDefault     BIT            = 0,
    @CreatedBy     BIGINT         = NULL,
    @MaxAddresses  INT            = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    IF NOT EXISTS (SELECT 1 FROM [people].[Persons] WHERE [Id] = @PersonId)
        THROW 52404, N'People.PersonNotFound|Profile not found.', 1;

    BEGIN TRAN;

    DECLARE @Count INT = (SELECT COUNT(*) FROM [people].[PersonAddresses] WITH (UPDLOCK, HOLDLOCK) WHERE [PersonId] = @PersonId AND [IsDeleted] = 0);

    IF @Count >= @MaxAddresses
        THROW 52400, N'People.AddressLimit|You can save up to 20 addresses. Delete one to add another.', 1;

    IF @Count = 0 SET @IsDefault = 1;

    IF @IsDefault = 1
        UPDATE [people].[PersonAddresses]
        SET [IsDefault] = 0, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @CreatedBy
        WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0;

    INSERT INTO [people].[Addresses] ([Line1], [Line2], [Landmark], [City], [StateId], [Pincode], [CountryId], [CreatedBy])
    VALUES (LTRIM(RTRIM(@Line1)), NULLIF(LTRIM(RTRIM(@Line2)), N''), NULLIF(LTRIM(RTRIM(@Landmark)), N''), LTRIM(RTRIM(@City)),
            @StateId, @Pincode, @CountryId, @CreatedBy);

    DECLARE @AddressId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [people].[PersonAddresses] ([PersonId], [AddressId], [Label], [ContactName], [ContactMobile], [IsDefault], [CreatedBy])
    VALUES (@PersonId, @AddressId, @Label, LTRIM(RTRIM(@ContactName)), @ContactMobile, @IsDefault, @CreatedBy);

    DECLARE @PersonAddressId BIGINT = SCOPE_IDENTITY();

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId, @PersonAddressId = @PersonAddressId;
END
GO
