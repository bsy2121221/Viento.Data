-- Called after a successful seller OTP. Creates the Draft seller for the user if there is none yet
-- (with the owner contact, the MobileVerified step and the first history row). Idempotent per user.
CREATE OR ALTER PROCEDURE [sellers].[usp_Seller_Create]
    @OwnerUserId BIGINT,
    @PersonId    BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @SellerId BIGINT, @IsNew BIT = 0;
    DECLARE @Alphabet CHAR (32) = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    DECLARE @Code VARCHAR (10), @Bytes VARBINARY (8), @i INT;

    BEGIN TRAN;

    SELECT @SellerId = [Id]
    FROM [sellers].[Sellers] WITH (UPDLOCK, HOLDLOCK)
    WHERE [OwnerUserId] = @OwnerUserId;

    IF @SellerId IS NULL
    BEGIN
        -- Public code: "VS" + 8 random characters (no 0/O/1/I so it can be read out on the phone).
        WHILE 1 = 1
        BEGIN
            SET @Bytes = CRYPT_GEN_RANDOM(8);
            SET @Code = 'VS';
            SET @i = 1;
            WHILE @i <= 8
            BEGIN
                SET @Code = @Code + SUBSTRING(@Alphabet, CAST(SUBSTRING(@Bytes, @i, 1) AS INT) % 32 + 1, 1);
                SET @i = @i + 1;
            END
            IF NOT EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [SellerCode] = @Code) BREAK;
        END

        INSERT INTO [sellers].[Sellers] ([SellerCode], [OwnerUserId], [Status], [CreatedAt], [CreatedBy])
        VALUES (@Code, @OwnerUserId, 1, @Now, @OwnerUserId);

        SET @SellerId = SCOPE_IDENTITY();
        SET @IsNew = 1;

        INSERT INTO [sellers].[SellerContacts] ([SellerId], [PersonId], [Role], [CreatedAt], [CreatedBy])
        VALUES (@SellerId, @PersonId, 1, @Now, @OwnerUserId);

        INSERT INTO [sellers].[SellerOnboardingSteps] ([SellerId], [Step], [CompletedAt])
        VALUES (@SellerId, 1, @Now);

        INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
        VALUES (@SellerId, NULL, 1, N'Seller account created after mobile verification.', @OwnerUserId, @Now);
    END

    COMMIT;

    SELECT @SellerId AS [SellerId], @IsNew AS [IsNew];
END
GO
