-- Links a people.Addresses row to the seller as its Registered (1), Pickup (2) or Return (3) address,
-- replacing the previous link of that type. Saving the pickup address completes step 4.
-- The address row is written first by people.usp_Address_Save in the same unit of work.
CREATE OR ALTER PROCEDURE [sellers].[usp_SellerAddress_Set]
    @SellerId      BIGINT,
    @Type          TINYINT,
    @AddressId     BIGINT,
    @ContactName   NVARCHAR (150),
    @ContactMobile VARCHAR (16),
    @UpdatedBy     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    IF @Type NOT BETWEEN 1 AND 3
        THROW 54400, N'Sellers.InvalidAddressType|Unknown address type.', 1;

    IF NULLIF(LTRIM(RTRIM(@ContactName)), N'') IS NULL
        THROW 54400, N'Sellers.ContactNameRequired|Enter the contact person for this address.', 1;

    BEGIN TRAN;

    EXEC [sellers].[usp_Seller_AssertEditable] @SellerId = @SellerId;

    UPDATE [sellers].[SellerAddresses]
    SET [AddressId]     = @AddressId,
        [ContactName]   = LTRIM(RTRIM(@ContactName)),
        [ContactMobile] = @ContactMobile,
        [UpdatedAt]     = @Now,
        [UpdatedBy]     = @UpdatedBy
    WHERE [SellerId] = @SellerId AND [Type] = @Type AND [IsDeleted] = 0;

    IF @@ROWCOUNT = 0
        INSERT INTO [sellers].[SellerAddresses] ([SellerId], [AddressId], [Type], [ContactName], [ContactMobile], [CreatedAt], [CreatedBy])
        VALUES (@SellerId, @AddressId, @Type, LTRIM(RTRIM(@ContactName)), @ContactMobile, @Now, @UpdatedBy);

    IF @Type = 2
        EXEC [sellers].[usp_SellerStep_Mark] @SellerId = @SellerId, @Step = 4;

    UPDATE [sellers].[Sellers] SET [UpdatedAt] = @Now, [UpdatedBy] = @UpdatedBy WHERE [Id] = @SellerId;

    COMMIT;
END
GO
