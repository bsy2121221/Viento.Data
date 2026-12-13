-- Email sign-up: creates a user with no mobile, the login email (not yet verified), the password hash and @RoleName.
-- The account cannot sign in with the password until the email is verified (identity.usp_UserToken_Consume, purpose 2).
-- An unverified sign-up with the same email that has no mobile, no social login and was never used is replaced
-- (the person may have lost the first email); any other existing account with the email gives 51409.
CREATE OR ALTER PROCEDURE [identity].[usp_User_CreateByEmail]
    @Email        NVARCHAR (256),
    @PasswordHash VARCHAR (100),
    @PersonId     BIGINT,
    @RoleName     VARCHAR (50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);
    DECLARE @UserId BIGINT, @Verified DATETIME2 (3), @Mobile VARCHAR (16), @LastLogin DATETIME2 (3);

    IF @RoleId IS NULL
        THROW 51400, N'Identity.UnknownRole|Unknown role.', 1;

    BEGIN TRAN;

    SELECT @UserId = [Id], @Verified = [EmailVerifiedAt], @Mobile = [MobileE164], @LastLogin = [LastLoginAt]
    FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Email] = @Email;

    IF @UserId IS NOT NULL
    BEGIN
        IF @Verified IS NOT NULL OR @Mobile IS NOT NULL OR @LastLogin IS NOT NULL
           OR EXISTS (SELECT 1 FROM [identity].[UserLogins] WHERE [UserId] = @UserId)
        BEGIN
            ROLLBACK;
            THROW 51409, N'Identity.EmailTaken|An account with this email already exists. Sign in, or use Forgot password.', 1;
        END

        UPDATE [identity].[Users]
        SET [PasswordHash] = @PasswordHash, [SecurityStamp] = NEWID(), [UpdatedAt] = @Now
        WHERE [Id] = @UserId;

        -- Links from the earlier sign-up must not verify the account with the new password.
        UPDATE [identity].[UserTokens] SET [UsedAt] = @Now WHERE [UserId] = @UserId AND [UsedAt] IS NULL;

        COMMIT;
        SELECT @UserId AS [UserId], CAST(0 AS BIT) AS [IsNew];
        RETURN;
    END

    INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [Email], [PasswordHash], [Status], [CreatedAt])
    VALUES (@PersonId, NULL, @Email, @PasswordHash, 1, @Now);
    SET @UserId = SCOPE_IDENTITY();

    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, @RoleId, @Now);

    COMMIT;

    SELECT @UserId AS [UserId], CAST(1 AS BIT) AS [IsNew];
END
GO
