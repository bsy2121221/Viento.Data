CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_SetDefault]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @UpdatedBy       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF NOT EXISTS (SELECT 1 FROM [people].[PersonAddresses] WITH (UPDLOCK, HOLDLOCK)
                   WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0)
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    UPDATE [people].[PersonAddresses]
    SET [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [PersonId] = @PersonId AND [IsDefault] = 1 AND [IsDeleted] = 0 AND [Id] <> @PersonAddressId;

    UPDATE [people].[PersonAddresses]
    SET [IsDefault] = 1, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId AND [IsDefault] = 0;

    COMMIT;

    EXEC [people].[usp_PersonAddress_List] @PersonId = @PersonId;
END
GO
