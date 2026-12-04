-- Seed (Phase 5): the VIENTo Official Store's registered/pickup address and (optionally) its GST details, so its
-- orders can be labelled and invoiced. CHANGE the values below to the real warehouse address and tax details before
-- running this in production. Safe to re-run: an address type the store already has is not replaced, and the
-- business details are added only when @Gstin is set and the store has none yet.
DECLARE @StoreSlug    VARCHAR (120)  = 'viento-official';
DECLARE @Line1        NVARCHAR (200) = N'VIENTo Warehouse, Plot 1 (CHANGE ME)';
DECLARE @Line2        NVARCHAR (200) = N'Okhla Industrial Area Phase 1';
DECLARE @City         NVARCHAR (100) = N'New Delhi';
DECLARE @StateCode    VARCHAR (5)    = 'DL';
DECLARE @Pincode      CHAR (6)       = '110020';
DECLARE @ContactName  NVARCHAR (150) = N'VIENTo Dispatch';
DECLARE @LegalName    NVARCHAR (200) = N'VIENTo Retail';
DECLARE @Gstin        CHAR (15)      = NULL;  -- e.g. '07ABCDE1234F1Z5'; NULL = invoices show "GSTIN: not registered"
DECLARE @Pan          CHAR (10)      = NULL;  -- required when @Gstin is set

DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
DECLARE @SellerId BIGINT, @OwnerMobile VARCHAR (16), @StateId INT, @CountryId SMALLINT, @AddressId BIGINT;

SELECT @SellerId = s.[Id], @OwnerMobile = u.[MobileE164]
FROM [sellers].[Sellers] s JOIN [identity].[Users] u ON u.[Id] = s.[OwnerUserId]
WHERE s.[Slug] = @StoreSlug;

SELECT @StateId = st.[Id], @CountryId = st.[CountryId] FROM [people].[States] st WHERE st.[Code] = @StateCode;

IF @SellerId IS NULL
    PRINT N'Official store not found: run the Phase 3 script first. Address not added.';
ELSE IF @StateId IS NULL
    THROW 50400, N'Seed.UnknownState|@StateCode is not in people.States.', 1;
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM [sellers].[SellerAddresses] WHERE [SellerId] = @SellerId AND [IsDeleted] = 0 AND [Type] IN (1, 2))
    BEGIN
        INSERT INTO [people].[Addresses] ([Line1], [Line2], [City], [StateId], [Pincode], [CountryId], [CreatedAt])
        VALUES (@Line1, @Line2, @City, @StateId, @Pincode, @CountryId, @Now);
        SET @AddressId = SCOPE_IDENTITY();

        -- The same location is the registered office and the pickup point (Return falls back to Pickup).
        INSERT INTO [sellers].[SellerAddresses] ([SellerId], [AddressId], [Type], [ContactName], [ContactMobile], [CreatedAt])
        VALUES (@SellerId, @AddressId, 1, @ContactName, @OwnerMobile, @Now),
               (@SellerId, @AddressId, 2, @ContactName, @OwnerMobile, @Now);
        PRINT N'Added the official store registered and pickup address';
    END

    IF @Gstin IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [sellers].[SellerBusinessDetails] WHERE [SellerId] = @SellerId)
    BEGIN
        INSERT INTO [sellers].[SellerBusinessDetails] ([SellerId], [BusinessType], [LegalName], [Gstin], [Pan], [CreatedAt])
        VALUES (@SellerId, 5, @LegalName, @Gstin, @Pan, @Now);
        PRINT N'Added the official store GST details';
    END
END
GO
