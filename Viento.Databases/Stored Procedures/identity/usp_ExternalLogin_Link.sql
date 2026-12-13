-- Links a Google / Facebook login to an existing user found by the provider's VERIFIED email (= Users.Email).
-- If that email was never verified (an email sign-up nobody confirmed), the provider proves ownership now: the
-- email is marked verified and the unconfirmed password and pending links are removed, so whoever typed that
-- password cannot get into the account (account pre-hijacking).
-- 51409 when the user already has a different account of the same provider linked.
CREATE OR ALTER PROCEDURE [identity].[usp_ExternalLogin_Link]
    @UserId      BIGINT,
    @Provider    TINYINT,
    @ProviderKey VARCHAR (128),
    @Email       NVARCHAR (256)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [identity].[UserLogins] WITH (UPDLOCK, HOLDLOCK)
               WHERE [UserId] = @UserId AND [Provider] = @Provider AND [ProviderKey] <> @ProviderKey)
    BEGIN
        ROLLBACK;
        THROW 51409, N'Identity.OtherSocialAccount|This email is already linked to a different account with the same provider.', 1;
    END

    IF NOT EXISTS (SELECT 1 FROM [identity].[UserLogins] WHERE [Provider] = @Provider AND [ProviderKey] = @ProviderKey)
        INSERT INTO [identity].[UserLogins] ([UserId], [Provider], [ProviderKey], [Email], [CreatedAt], [LastUsedAt])
        VALUES (@UserId, @Provider, @ProviderKey, @Email, @Now, @Now);

    IF EXISTS (SELECT 1 FROM [identity].[Users] WHERE [Id] = @UserId AND [EmailVerifiedAt] IS NULL AND [Email] = @Email)
    BEGIN
        UPDATE [identity].[Users]
        SET [EmailVerifiedAt] = @Now,
            [PasswordHash]    = CASE WHEN [MobileE164] IS NULL THEN NULL ELSE [PasswordHash] END,
            [SecurityStamp]   = NEWID(),
            [UpdatedAt]       = @Now
        WHERE [Id] = @UserId;

        UPDATE [identity].[UserTokens] SET [UsedAt] = @Now WHERE [UserId] = @UserId AND [UsedAt] IS NULL;
    END

    COMMIT;
END
GO
