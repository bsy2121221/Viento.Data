-- Edits an address book entry owned by @PersonId (another person's entry returns "not found").
-- Past orders are not affected because orders keep their own address snapshot.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Update]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @Label           TINYINT,
    @ContactName     NVARCHAR (150),
    @ContactMobile   VARCHAR (16),
    @Line1           NVARCHAR (200),
    @Line2           NVARCHAR (200) = NULL,
    @Landmark        NVARCHAR (100) = NULL,
    @City            NVARCHAR (100),
    @StateId         INT,
    @Pincode         CHAR (6),
    @IsDefault       BIT            = 0,
    @RowVer          BINARY (8)     = NULL,
    @UpdatedBy       BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    BEGIN TRAN;

    DECLARE @AddressId BIGINT, @CurrentRowVer BINARY (8), @WasDefault BIT;

    SELECT @AddressId = [AddressId], @CurrentRowVer = [RowVer], @WasDefault = [IsDefault]
    FROM [people].[PersonAddresses] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0;

    IF @AddressId IS NULL
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 52409, N'People.Concurrency|This address was changed elsewhere. Reload and try again.', 1;

    -- The default can be moved to another address but not simply switched off.
    IF @WasDefault = 1 SET @IsDefault = 1;

    IF @IsDefault = 1 AND @WasDefault = 0
        UPDATE [people].[PersonAddresses]
        SET [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
        WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0;

    UPDATE [people].[Addresses]
    SET [Line1] = LTRIM(RTRIM(@Line1)), [Line2] = NULLIF(LTRIM(RTRIM(@Line2)), N''), [Landmark] = NULLIF(LTRIM(RTRIM(@Landmark)), N''),
        [City] = LTRIM(RTRIM(@City)), [StateId] = @StateId, [Pincode] = @Pincode, [CountryId] = @CountryId,
        [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @AddressId;

    UPDATE [people].[PersonAddresses]
    SET [Label] = @Label, [ContactName] = LTRIM(RTRIM(@ContactName)), [ContactMobile] = @ContactMobile, [IsDefault] = @IsDefault,
        [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId;

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId, @PersonAddressId = @PersonAddressId;
END
GO
