-- Removes an address from the address book (soft delete). If it was the default, the most recently
-- used remaining address becomes the default.
CREATE OR ALTER PROCEDURE [people].[usp_PersonAddress_Delete]
    @PersonId        BIGINT,
    @PersonAddressId BIGINT,
    @UpdatedBy       BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @WasDefault BIT;

    BEGIN TRAN;

    SELECT @WasDefault = [IsDefault]
    FROM [people].[PersonAddresses] WITH (UPDLOCK, ROWLOCK)
    WHERE [Id] = @PersonAddressId AND [PersonId] = @PersonId AND [IsDeleted] = 0;

    IF @WasDefault IS NULL
        THROW 52404, N'People.AddressNotFound|Address not found.', 1;

    UPDATE [people].[PersonAddresses]
    SET [IsDeleted] = 1, [DeletedAt] = @Now, [IsDefault] = 0, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
    WHERE [Id] = @PersonAddressId;

    IF @WasDefault = 1
        UPDATE TOP (1) pa
        SET [IsDefault] = 1, [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy
        FROM [people].[PersonAddresses] pa
        WHERE pa.[Id] =
        (
            SELECT TOP (1) [Id]
            FROM [people].[PersonAddresses]
            WHERE [PersonId] = @PersonId AND [IsDeleted] = 0
            ORDER BY ISNULL([UpdatedAt], [CreatedAt]) DESC
        );

    COMMIT;
END
GO
