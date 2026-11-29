-- Inserts (@AddressId NULL) or updates a bare people.Addresses row and returns its id.
-- Used by modules that link addresses through their own tables (e.g. sellers.SellerAddresses).
-- The caller must only pass an @AddressId it got from its own link table.
CREATE OR ALTER PROCEDURE [people].[usp_Address_Save]
    @AddressId BIGINT         = NULL,
    @Line1     NVARCHAR (200),
    @Line2     NVARCHAR (200) = NULL,
    @Landmark  NVARCHAR (100) = NULL,
    @City      NVARCHAR (100),
    @StateId   INT,
    @Pincode   CHAR (6),
    @UpdatedBy BIGINT         = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CountryId SMALLINT = (SELECT [CountryId] FROM [people].[States] WHERE [Id] = @StateId AND [IsActive] = 1);
    DECLARE @PinStateId INT = (SELECT [StateId] FROM [people].[Pincodes] WHERE [Pincode] = @Pincode);

    IF @CountryId IS NULL
        THROW 52400, N'People.InvalidState|Select a valid state.', 1;

    IF @PinStateId IS NOT NULL AND @PinStateId <> @StateId
        THROW 52400, N'People.PincodeStateMismatch|This PIN code does not belong to the selected state.', 1;

    IF NULLIF(LTRIM(RTRIM(@Line1)), N'') IS NULL OR NULLIF(LTRIM(RTRIM(@City)), N'') IS NULL
        THROW 52400, N'People.AddressIncomplete|Enter the address and city.', 1;

    IF @AddressId IS NOT NULL
    BEGIN
        UPDATE [people].[Addresses]
        SET [Line1]     = LTRIM(RTRIM(@Line1)),
            [Line2]     = NULLIF(LTRIM(RTRIM(@Line2)), N''),
            [Landmark]  = NULLIF(LTRIM(RTRIM(@Landmark)), N''),
            [City]      = LTRIM(RTRIM(@City)),
            [StateId]   = @StateId,
            [Pincode]   = @Pincode,
            [CountryId] = @CountryId,
            [UpdatedAt] = SYSUTCDATETIME(),
            [UpdatedBy] = @UpdatedBy
        WHERE [Id] = @AddressId;

        IF @@ROWCOUNT = 0
            THROW 52404, N'People.AddressNotFound|Address not found.', 1;
    END
    ELSE
    BEGIN
        INSERT INTO [people].[Addresses] ([Line1], [Line2], [Landmark], [City], [StateId], [Pincode], [CountryId], [CreatedBy])
        VALUES (LTRIM(RTRIM(@Line1)), NULLIF(LTRIM(RTRIM(@Line2)), N''), NULLIF(LTRIM(RTRIM(@Landmark)), N''), LTRIM(RTRIM(@City)),
                @StateId, @Pincode, @CountryId, @UpdatedBy);

        SET @AddressId = SCOPE_IDENTITY();
    END

    SELECT @AddressId AS [AddressId];
END
GO
