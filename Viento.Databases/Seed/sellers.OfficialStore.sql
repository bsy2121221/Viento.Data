-- Seed: the VIENTo Official Store, the platform's own seller (approved, auto-approves its products).
-- Its owner is a seller login on @OwnerMobile: sign in on /sell with that number (OTP) to manage the official products.
-- CHANGE @OwnerMobile to a number the VIENTo team controls before running this in production. The number must not
-- belong to an admin (admins sign in on /admin/login only). Safe to re-run: nothing is inserted twice.
DECLARE @OwnerMobile VARCHAR (16) = '+919000000000';
DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
DECLARE @UserId BIGINT, @PersonId BIGINT, @SellerId BIGINT;

SELECT @UserId = [Id], @PersonId = [PersonId] FROM [identity].[Users] WHERE [MobileE164] = @OwnerMobile;

IF @UserId IS NULL
BEGIN
    INSERT INTO [people].[Persons] ([FirstName], [LastName], [Email], [CreatedAt])
    VALUES (N'VIENTo', N'Official Store', N'admin@vientobazar.com', @Now);
    SET @PersonId = SCOPE_IDENTITY();

    INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [MobileVerifiedAt], [Status], [CreatedAt])
    VALUES (@PersonId, @OwnerMobile, @Now, 1, @Now);
    SET @UserId = SCOPE_IDENTITY();
    PRINT N'Created the official store owner login ' + @OwnerMobile;
END
ELSE IF @PersonId IS NULL
BEGIN
    INSERT INTO [people].[Persons] ([FirstName], [LastName], [CreatedAt]) VALUES (N'VIENTo', N'Official Store', @Now);
    SET @PersonId = SCOPE_IDENTITY();
    UPDATE [identity].[Users] SET [PersonId] = @PersonId, [UpdatedAt] = @Now WHERE [Id] = @UserId;
END

IF EXISTS (SELECT 1 FROM [identity].[UserRoles] ur JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
           WHERE ur.[UserId] = @UserId AND r.[Name] IN ('Admin', 'SuperAdmin'))
    THROW 50400, N'Seed.OwnerIsAdmin|The official store owner mobile belongs to an admin. Change @OwnerMobile and run again.', 1;

IF NOT EXISTS (SELECT 1 FROM [identity].[UserRoles] WHERE [UserId] = @UserId AND [RoleId] = 2)
    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, 2, @Now);

SELECT @SellerId = [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official';

IF @SellerId IS NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [sellers].[Sellers] WHERE [OwnerUserId] = @UserId)
        THROW 50409, N'Seed.OwnerHasSeller|This mobile already owns another seller account. Change @OwnerMobile and run again.', 1;

    INSERT INTO [sellers].[Sellers]
        ([SellerCode], [OwnerUserId], [StoreName], [Slug], [Description], [SupportEmail], [Status], [IsOfficialStore],
         [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VSVIENTO01', @UserId, N'VIENTo Official Store', 'viento-official',
         N'Sealing machines, handcrafted décor and dinnerware, sold and shipped directly by VIENTo.',
         N'admin@vientobazar.com', 5, 1, @Now, @Now, @Now, @UserId);
    SET @SellerId = SCOPE_IDENTITY();

    INSERT INTO [sellers].[SellerContacts] ([SellerId], [PersonId], [Role], [CreatedAt], [CreatedBy])
    VALUES (@SellerId, @PersonId, 1, @Now, @UserId);

    INSERT INTO [sellers].[SellerStatusHistory] ([SellerId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@SellerId, NULL, 5, N'Platform official store (seed).', @UserId, @Now);

    PRINT N'Created the VIENTo Official Store';
END

INSERT INTO [sellers].[SellerCategories] ([SellerId], [CategorySlug], [CategoryId], [CreatedAt])
SELECT @SellerId, c.[Slug], c.[Id], @Now
FROM [catalog].[Categories] c
WHERE c.[Slug] IN ('power-tools', 'home-decor-gifts', 'home-kitchen')
  AND NOT EXISTS (SELECT 1 FROM [sellers].[SellerCategories] x WHERE x.[SellerId] = @SellerId AND x.[CategorySlug] = c.[Slug]);
GO
