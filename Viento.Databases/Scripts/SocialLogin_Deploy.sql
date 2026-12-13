/* =====================================================================
   VIENTO - Social / email sign-in, password reset, admin alerts and go-live clean-up
   (before Phase 8). Run in SSMS against the Viento database, after Phase7_Deploy.sql and WhatsAppOtp_Setting.sql.
   - identity.Users.MobileE164 becomes optional; new identity.UserLogins (Google / Facebook) and identity.UserTokens
     (password reset / email verification links); new support.ContactMessages (Contact us form).
   - New settings in Admin > Settings > "Login & sign-in options" and support.adminInboxEmail.
   - Admin alert templates (new ticket, contact message).
   - Removes the client-demo wording from settings, CMS pages and the home page.
   Safe to run more than once. Built from the individual files in this project; edit those, not this file.
   ===================================================================== */
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT N'--- Existing tables ---';
GO

-- Social / email login: changes to tables created in Phase 1, for an existing database. Safe to run more than once.
-- 1) identity.Users.MobileE164 becomes optional (Google, Facebook and email accounts may have no mobile);
--    the unique constraint is replaced by a filtered unique index so many users can have no mobile.
-- 2) identity.LoginAudit.Method allows 5 = Google and 6 = Facebook.
IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = N'UQ_Users_MobileE164' AND parent_object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    ALTER TABLE [identity].[Users] DROP CONSTRAINT [UQ_Users_MobileE164];
    PRINT N'Dropped constraint UQ_Users_MobileE164';
END
GO

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'[identity].[Users]') AND name = N'MobileE164' AND is_nullable = 0)
BEGIN
    ALTER TABLE [identity].[Users] ALTER COLUMN [MobileE164] VARCHAR (16) NULL;
    PRINT N'identity.Users.MobileE164 is now nullable';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Users_MobileE164' AND object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Users_MobileE164]
        ON [identity].[Users] ([MobileE164] ASC)
        WHERE ([MobileE164] IS NOT NULL);
    PRINT N'Created index UX_Users_MobileE164';
END
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_LoginAudit_Method'
           AND parent_object_id = OBJECT_ID(N'[identity].[LoginAudit]') AND definition NOT LIKE N'%6%')
BEGIN
    ALTER TABLE [identity].[LoginAudit] DROP CONSTRAINT [CK_LoginAudit_Method];
    ALTER TABLE [identity].[LoginAudit] ADD CONSTRAINT [CK_LoginAudit_Method] CHECK ([Method] BETWEEN 1 AND 6);
    PRINT N'CK_LoginAudit_Method now allows Google (5) and Facebook (6)';
END
GO

PRINT N'--- New tables ---';
GO

-- Tables/identity/UserLogins.sql
IF OBJECT_ID(N'[identity].[UserLogins]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[UserLogins]
    (
        [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
        [UserId]      BIGINT         NOT NULL,
        [Provider]    TINYINT        NOT NULL,
        [ProviderKey] VARCHAR (128)  NOT NULL,
        [Email]       NVARCHAR (256) NULL,
        [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_UserLogins_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [LastUsedAt]  DATETIME2 (3)  NULL,
        CONSTRAINT [PK_UserLogins] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_UserLogins_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_UserLogins_Provider_Key] UNIQUE NONCLUSTERED ([Provider] ASC, [ProviderKey] ASC),
        CONSTRAINT [CK_UserLogins_Provider] CHECK ([Provider] IN (1, 2))
    );
    PRINT N'Created [identity].[UserLogins]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_UserLogins_User' AND object_id = OBJECT_ID(N'[identity].[UserLogins]'))
    CREATE NONCLUSTERED INDEX [IX_UserLogins_User] ON [identity].[UserLogins] ([UserId] ASC);
GO

-- Tables/identity/UserTokens.sql
IF OBJECT_ID(N'[identity].[UserTokens]', N'U') IS NULL
BEGIN
    CREATE TABLE [identity].[UserTokens]
    (
        [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
        [UserId]    BIGINT         NOT NULL,
        [Purpose]   TINYINT        NOT NULL,
        [TokenHash] CHAR (64)      NOT NULL,
        [Email]     NVARCHAR (256) NOT NULL,
        [ExpiresAt] DATETIME2 (3)  NOT NULL,
        [UsedAt]    DATETIME2 (3)  NULL,
        [IpHash]    CHAR (64)      NULL,
        [CreatedAt] DATETIME2 (3)  NOT NULL CONSTRAINT [DF_UserTokens_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_UserTokens] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [FK_UserTokens_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
        CONSTRAINT [UQ_UserTokens_TokenHash] UNIQUE NONCLUSTERED ([TokenHash] ASC),
        CONSTRAINT [CK_UserTokens_Purpose] CHECK ([Purpose] IN (1, 2))
    );
    PRINT N'Created [identity].[UserTokens]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_UserTokens_User_Purpose' AND object_id = OBJECT_ID(N'[identity].[UserTokens]'))
    CREATE NONCLUSTERED INDEX [IX_UserTokens_User_Purpose] ON [identity].[UserTokens] ([UserId] ASC, [Purpose] ASC, [CreatedAt] DESC);
GO

-- Tables/support/ContactMessages.sql
IF OBJECT_ID(N'[support].[ContactMessages]', N'U') IS NULL
BEGIN
    CREATE TABLE [support].[ContactMessages]
    (
        [Id]        BIGINT          IDENTITY (1, 1) NOT NULL,
        [Name]      NVARCHAR (150)  NOT NULL,
        [Email]     NVARCHAR (256)  NOT NULL,
        [Phone]     VARCHAR (20)    NULL,
        [Subject]   NVARCHAR (200)  NOT NULL,
        [Message]   NVARCHAR (4000) NOT NULL,
        [UserId]    BIGINT          NULL,
        [Status]    TINYINT         NOT NULL CONSTRAINT [DF_ContactMessages_Status] DEFAULT (1),
        [IpHash]    CHAR (64)       NULL,
        [CreatedAt] DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ContactMessages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [HandledAt] DATETIME2 (3)   NULL,
        [HandledBy] BIGINT          NULL,
        CONSTRAINT [PK_ContactMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_ContactMessages_Status] CHECK ([Status] IN (1, 2))
    );
    PRINT N'Created [support].[ContactMessages]';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_ContactMessages_Status_CreatedAt' AND object_id = OBJECT_ID(N'[support].[ContactMessages]'))
    CREATE NONCLUSTERED INDEX [IX_ContactMessages_Status_CreatedAt] ON [support].[ContactMessages] ([Status] ASC, [CreatedAt] DESC);
GO

PRINT N'--- Procedures ---';
GO

-- Stored Procedures/identity/usp_User_GetAuth.sql
-- Loads everything needed to sign a user in, by exactly one of @UserId, @MobileE164 or @Email.
-- Result sets: 1) user row (0 or 1), 2) role names, 3) permission codes.
-- PasswordHash is returned for the password checks only; the API never sends it to clients.
CREATE OR ALTER PROCEDURE [identity].[usp_User_GetAuth]
    @UserId     BIGINT         = NULL,
    @MobileE164 VARCHAR (16)   = NULL,
    @Email      NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT =
    (
        SELECT [Id]
        FROM [identity].[Users]
        WHERE (@UserId IS NOT NULL AND [Id] = @UserId)
           OR (@UserId IS NULL AND @MobileE164 IS NOT NULL AND [MobileE164] = @MobileE164)
           OR (@UserId IS NULL AND @MobileE164 IS NULL AND @Email IS NOT NULL AND [Email] = @Email)
    );

    SELECT
        [Id], [PersonId], [MobileE164], [MobileVerifiedAt], [Email], [EmailVerifiedAt], [PasswordHash],
        [Status], [SecurityStamp], [FailedLoginCount], [LockoutEndAt], [LastLoginAt], [CreatedAt]
    FROM [identity].[Users]
    WHERE [Id] = @Id;

    SELECT r.[Name]
    FROM [identity].[UserRoles] ur
    JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
    WHERE ur.[UserId] = @Id
    ORDER BY r.[Id];

    SELECT DISTINCT p.[Code]
    FROM [identity].[UserRoles] ur
    JOIN [identity].[RolePermissions] rp ON rp.[RoleId] = ur.[RoleId]
    JOIN [identity].[Permissions] p ON p.[Id] = rp.[PermissionId]
    WHERE ur.[UserId] = @Id;
END
GO

-- Stored Procedures/identity/usp_User_RecordLogin.sql
-- Successful sign-in: updates LastLoginAt, clears failed-attempt counters and writes the audit row.
-- @Method: 1 = Otp, 2 = Password, 3 = Refresh, 5 = Google, 6 = Facebook.
CREATE OR ALTER PROCEDURE [identity].[usp_User_RecordLogin]
    @UserId     BIGINT,
    @Method     TINYINT,
    @Identifier NVARCHAR (256) = NULL,
    @IpHash     CHAR (64)      = NULL,
    @UserAgent  NVARCHAR (256) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF @Method IN (1, 2, 5, 6)
        UPDATE [identity].[Users]
        SET [LastLoginAt] = @Now, [FailedLoginCount] = 0, [LockoutEndAt] = NULL
        WHERE [Id] = @UserId;

    INSERT INTO [identity].[LoginAudit] ([UserId], [Identifier], [Method], [Success], [IpHash], [UserAgent], [At])
    VALUES (@UserId, @Identifier, @Method, 1, @IpHash, LEFT(@UserAgent, 256), @Now);

    COMMIT;
END
GO

-- Stored Procedures/identity/usp_User_CreateByEmail.sql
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

-- Stored Procedures/identity/usp_User_SetPassword.sql
-- Sets a new password (reset link, or change while signed in). Clears the lockout, rotates the security stamp and,
-- with @RevokeSessions = 1, signs the user out everywhere. @VerifyEmail = 1 (reset link opened) marks the login
-- email verified, since the link proves the person owns it.
CREATE OR ALTER PROCEDURE [identity].[usp_User_SetPassword]
    @UserId         BIGINT,
    @PasswordHash   VARCHAR (100),
    @VerifyEmail    BIT = 0,
    @RevokeSessions BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    UPDATE [identity].[Users]
    SET [PasswordHash]     = @PasswordHash,
        [SecurityStamp]    = NEWID(),
        [FailedLoginCount] = 0,
        [LockoutEndAt]     = NULL,
        [EmailVerifiedAt]  = CASE WHEN @VerifyEmail = 1 AND [Email] IS NOT NULL THEN ISNULL([EmailVerifiedAt], @Now) ELSE [EmailVerifiedAt] END,
        [UpdatedAt]        = @Now,
        [UpdatedBy]        = @UserId
    WHERE [Id] = @UserId;

    IF @@ROWCOUNT = 0
    BEGIN
        ROLLBACK;
        THROW 51404, N'Identity.UserNotFound|Account not found.', 1;
    END

    IF @RevokeSessions = 1
        UPDATE [identity].[RefreshTokens]
        SET [RevokedAt] = @Now, [RevokedReason] = 'password-changed'
        WHERE [UserId] = @UserId AND [RevokedAt] IS NULL;

    COMMIT;
END
GO

-- Stored Procedures/identity/usp_User_ListAdmins.sql
-- Active admins (Admin or SuperAdmin role) for admin alerts in the notification bell (new tickets, contact messages).
CREATE OR ALTER PROCEDURE [identity].[usp_User_ListAdmins]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT DISTINCT u.[Id]
    FROM [identity].[Users] u
    JOIN [identity].[UserRoles] ur ON ur.[UserId] = u.[Id]
    JOIN [identity].[Roles] r ON r.[Id] = ur.[RoleId]
    WHERE r.[Name] IN ('Admin', 'SuperAdmin') AND u.[Status] = 1;
END
GO

-- Stored Procedures/identity/usp_UserToken_Create.sql
-- Stores a new one-time email link (Purpose 1 = password reset, 2 = email verification) and cancels the user's
-- earlier unused links of the same purpose. Returns Created = 0 (and stores nothing) when @MaxPerHour links were
-- already sent to this user in the last hour, so the caller can stay silent instead of revealing anything.
CREATE OR ALTER PROCEDURE [identity].[usp_UserToken_Create]
    @UserId     BIGINT,
    @Purpose    TINYINT,
    @TokenHash  CHAR (64),
    @Email      NVARCHAR (256),
    @TtlMinutes INT,
    @MaxPerHour INT = 5,
    @IpHash     CHAR (64) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();

    BEGIN TRAN;

    IF (SELECT COUNT(*) FROM [identity].[UserTokens] WITH (UPDLOCK, HOLDLOCK)
        WHERE [UserId] = @UserId AND [Purpose] = @Purpose AND [CreatedAt] > DATEADD(HOUR, -1, @Now)) >= @MaxPerHour
    BEGIN
        COMMIT;
        SELECT CAST(0 AS BIT) AS [Created];
        RETURN;
    END

    UPDATE [identity].[UserTokens]
    SET [UsedAt] = @Now
    WHERE [UserId] = @UserId AND [Purpose] = @Purpose AND [UsedAt] IS NULL;

    INSERT INTO [identity].[UserTokens] ([UserId], [Purpose], [TokenHash], [Email], [ExpiresAt], [IpHash], [CreatedAt])
    VALUES (@UserId, @Purpose, @TokenHash, @Email, DATEADD(MINUTE, @TtlMinutes, @Now), @IpHash, @Now);

    COMMIT;

    SELECT CAST(1 AS BIT) AS [Created];
END
GO

-- Stored Procedures/identity/usp_UserToken_Consume.sql
-- Uses a one-time email link. Returns one row (UserId) when the token exists, has the purpose, is unused, not expired
-- and was sent to the user's current login email; the token is marked used at once, so it never works twice.
-- Email verification (purpose 2) also sets Users.EmailVerifiedAt. No row = invalid or expired link.
CREATE OR ALTER PROCEDURE [identity].[usp_UserToken_Consume]
    @TokenHash CHAR (64),
    @Purpose   TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @Used TABLE ([UserId] BIGINT, [Email] NVARCHAR (256));

    BEGIN TRAN;

    UPDATE t
    SET t.[UsedAt] = @Now
    OUTPUT inserted.[UserId], inserted.[Email] INTO @Used
    FROM [identity].[UserTokens] t
    JOIN [identity].[Users] u ON u.[Id] = t.[UserId]
    WHERE t.[TokenHash] = @TokenHash AND t.[Purpose] = @Purpose AND t.[UsedAt] IS NULL AND t.[ExpiresAt] > @Now
      AND u.[Email] = t.[Email] AND u.[Status] = 1;

    IF @Purpose = 2
        UPDATE u
        SET u.[EmailVerifiedAt] = ISNULL(u.[EmailVerifiedAt], @Now), u.[UpdatedAt] = @Now
        FROM [identity].[Users] u
        JOIN @Used x ON x.[UserId] = u.[Id];

    COMMIT;

    SELECT [UserId] FROM @Used;
END
GO

-- Stored Procedures/identity/usp_ExternalLogin_Find.sql
-- Google / Facebook sign-in: the user already linked to (@Provider, @ProviderKey), if any. Updates LastUsedAt.
-- Provider: 1 = Google, 2 = Facebook.
CREATE OR ALTER PROCEDURE [identity].[usp_ExternalLogin_Find]
    @Provider    TINYINT,
    @ProviderKey VARCHAR (128)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [identity].[UserLogins]
    SET [LastUsedAt] = SYSUTCDATETIME()
    OUTPUT inserted.[UserId]
    WHERE [Provider] = @Provider AND [ProviderKey] = @ProviderKey;
END
GO

-- Stored Procedures/identity/usp_ExternalLogin_Link.sql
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

-- Stored Procedures/identity/usp_User_CreateExternal.sql
-- First Google / Facebook sign-in with no matching account: creates the user (no mobile; @Email is the provider's
-- verified email or NULL), gives it @RoleName and links the provider login. Returns the new UserId.
CREATE OR ALTER PROCEDURE [identity].[usp_User_CreateExternal]
    @Email       NVARCHAR (256) = NULL,
    @PersonId    BIGINT,
    @RoleName    VARCHAR (50),
    @Provider    TINYINT,
    @ProviderKey VARCHAR (128)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);
    DECLARE @UserId BIGINT;

    IF @RoleId IS NULL
        THROW 51400, N'Identity.UnknownRole|Unknown role.', 1;

    BEGIN TRAN;

    IF @Email IS NOT NULL AND EXISTS (SELECT 1 FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK) WHERE [Email] = @Email)
    BEGIN
        ROLLBACK;
        THROW 51409, N'Identity.EmailTaken|An account with this email already exists. Please try again.', 1;
    END

    INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [Email], [EmailVerifiedAt], [Status], [CreatedAt])
    VALUES (@PersonId, NULL, @Email, CASE WHEN @Email IS NULL THEN NULL ELSE @Now END, 1, @Now);
    SET @UserId = SCOPE_IDENTITY();

    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, @RoleId, @Now);

    INSERT INTO [identity].[UserLogins] ([UserId], [Provider], [ProviderKey], [Email], [CreatedAt], [LastUsedAt])
    VALUES (@UserId, @Provider, @ProviderKey, @Email, @Now, @Now);

    COMMIT;

    SELECT @UserId;
END
GO

-- Stored Procedures/support/usp_ContactMessage_Create.sql
-- A message from the storefront "Contact us" form. Returns the new Id. The API also queues the admin alert
-- (email to the admin inbox + the admins' bell) in the same transaction.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_Create]
    @Name    NVARCHAR (150),
    @Email   NVARCHAR (256),
    @Phone   VARCHAR (20)    = NULL,
    @Subject NVARCHAR (200),
    @Message NVARCHAR (4000),
    @UserId  BIGINT          = NULL,
    @IpHash  CHAR (64)       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [support].[ContactMessages] ([Name], [Email], [Phone], [Subject], [Message], [UserId], [IpHash])
    VALUES (@Name, @Email, @Phone, @Subject, @Message, @UserId, @IpHash);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT);
END
GO

-- Stored Procedures/support/usp_ContactMessage_List.sql
-- Admin list of contact-form messages, newest first. @Status NULL = all, 1 = new, 2 = handled.
-- @Search matches name, email, phone and subject. Result sets: 1) page rows, 2) total count, 3) count of new messages.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_List]
    @Status     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (102) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
        ELSE N'%' + REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%' END;

    SELECT m.[Id], m.[Name], m.[Email], m.[Phone], m.[Subject], m.[Message], m.[UserId], m.[Status],
           m.[CreatedAt], m.[HandledAt], m.[HandledBy]
    FROM [support].[ContactMessages] m
    WHERE (@Status IS NULL OR m.[Status] = @Status)
      AND (@Like IS NULL OR m.[Name] LIKE @Like OR m.[Email] LIKE @Like OR m.[Phone] LIKE @Like OR m.[Subject] LIKE @Like)
    ORDER BY m.[CreatedAt] DESC, m.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*)
    FROM [support].[ContactMessages] m
    WHERE (@Status IS NULL OR m.[Status] = @Status)
      AND (@Like IS NULL OR m.[Name] LIKE @Like OR m.[Email] LIKE @Like OR m.[Phone] LIKE @Like OR m.[Subject] LIKE @Like);

    SELECT COUNT(*) FROM [support].[ContactMessages] WHERE [Status] = 1;
END
GO

-- Stored Procedures/support/usp_ContactMessage_SetStatus.sql
-- Marks a contact-form message handled (2) or back to new (1). 65404 when it does not exist.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_SetStatus]
    @Id     BIGINT,
    @Status TINYINT,
    @By     BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 65400, N'Support.InvalidStatus|Choose new or handled.', 1;

    UPDATE [support].[ContactMessages]
    SET [Status]    = @Status,
        [HandledAt] = CASE WHEN @Status = 2 THEN SYSUTCDATETIME() END,
        [HandledBy] = CASE WHEN @Status = 2 THEN @By END
    WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 65404, N'Support.ContactMessageNotFound|Message not found.', 1;
END
GO

PRINT N'--- Seed ---';
GO

-- Seed/content.PlatformSettings.sql
-- Seed (Phase 6): platform settings the storefront used to hard-code. Safe to re-run: a missing key is added with its
-- default value; existing keys keep the value an admin saved (only the label, description, type and group are refreshed).
MERGE [content].[PlatformSettings] AS t
USING (VALUES
    -- Key                     Value                                                                                                   Type         Group      Label                          Description                                                                                         Public Sort
    ('store.announcements',   N'Free shipping on orders above ₹2,000
Cash on delivery available
7-day easy returns
Now open for sellers: list your products on VIENTo
Shop 10+ categories from trusted sellers',                                                                                          'multiline', 'store',   N'Announcement bar',           N'Messages scrolling in the bar at the top of every page. One message per line; leave empty to hide the bar.', 1, 10),
    ('store.footerAbout',     N'A growing marketplace for home, kitchen, fashion, tools and more, from VIENTo and trusted sellers across India.', 'text', 'store', N'Footer description', N'Short text under the logo in the site footer.',                                                       1, 30),
    ('store.footerNote',      N'',                                                                                                   'text',      'store',   N'Footer note',                N'Text after the copyright line at the bottom of every page.',                                       1, 40),
    ('support.email',         N'admin@vientobazar.com',                                                                              'email',     'support', N'Support email',              N'Shown on the contact page, the home page and the footer.',                                         1, 10),
    ('support.phone',         N'',                                                                                                   'phone',     'support', N'Support phone',              N'Shown on the contact page, the home page and the footer.',                                         1, 20),
    ('support.hours',         N'Mon–Sat, 10 AM – 7 PM IST',                                                                          'text',      'support', N'Support hours',              N'When the support team answers calls and messages.',                                                 1, 30),
    ('company.address',       N'VIENTo Packaging Solutions, Industrial Area Phase II, India',                                        'text',      'company', N'Company address',            N'Registered or office address shown in the footer and on the contact page.',                        1, 10),
    ('company.legalName',     N'VIENTo',                                                                                             'text',      'company', N'Company name',               N'Name used in the copyright line.',                                                                  1, 20),
    ('whatsapp.chatEnabled',  N'false',                                                                                              'bool',      'whatsapp', N'WhatsApp "Chat with us" button', N'Shows a WhatsApp chat button on product and contact pages (needs the number below).',          1, 10),
    ('whatsapp.number',       N'',                                                                                                   'phone',     'whatsapp', N'WhatsApp number',           N'Number with country code, digits only, e.g. 919000000000.',                                         1, 20),
    ('social.instagram',      N'',                                                                                                   'url',       'social',  N'Instagram',                  N'Full https:// link. Leave empty to hide the icon.',                                                1, 10),
    ('social.facebook',       N'',                                                                                                   'url',       'social',  N'Facebook',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 20),
    ('social.youtube',        N'',                                                                                                   'url',       'social',  N'YouTube',                    N'Full https:// link. Leave empty to hide the icon.',                                                1, 30),
    ('social.x',              N'',                                                                                                   'url',       'social',  N'X (Twitter)',                N'Full https:// link. Leave empty to hide the icon.',                                                1, 40),
    ('social.linkedin',       N'',                                                                                                   'url',       'social',  N'LinkedIn',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 50),
    ('otp.whatsappEnabled',   N'false',                                                                                              'bool',      'login',   N'Send login / sign-up OTP on WhatsApp', N'On: OTP codes go to the user''s WhatsApp (Meta Cloud API). Off: OTP goes by SMS. Switch off once the SMS DLT template is approved.', 0, 10),
    -- Sign-in options (customer login page). Client ID / App ID are public by design; the Facebook App Secret stays in API config (Auth:Facebook:AppSecret).
    ('auth.passwordEnabled',  N'true',  'bool', 'login', N'Email / mobile + password sign-in', N'Shows "Sign in with password", "Create account with email" and "Forgot password" on the login page. Mobile OTP sign-in is always available.', 1, 20),
    ('auth.googleEnabled',    N'false', 'bool', 'login', N'Sign in with Google', N'Shows the Google button on the login page. Needs the Google Client ID below.', 1, 30),
    ('auth.googleClientId',   N'',      'text', 'login', N'Google OAuth Client ID', N'From Google Cloud Console > APIs & Services > Credentials > OAuth client ID (Web application), e.g. 1234-abc.apps.googleusercontent.com. Add https://vientobazar.com to Authorised JavaScript origins.', 1, 40),
    ('auth.facebookEnabled',  N'false', 'bool', 'login', N'Sign in with Facebook', N'Shows the Facebook button on the login page. Needs the Facebook App ID below and the App Secret in the API configuration.', 1, 50),
    ('auth.facebookAppId',    N'',      'text', 'login', N'Facebook App ID', N'From developers.facebook.com > your app > App settings > Basic. Add vientobazar.com to App domains and enable Facebook Login for the website.', 1, 60),
    ('support.adminInboxEmail', N'admin@vientobazar.com', 'email', 'support', N'Admin inbox for tickets and contact messages', N'New support tickets and Contact us messages are emailed here. Admins also see them in the notification bell.', 0, 40),
    ('ops.alertEmail',       N'admin@vientobazar.com',                                                                              'email',     'operations', N'Operations alert email',  N'Internal address for operational alerts. Not shown on the storefront.',                            0, 10)
) AS s ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
ON t.[Key] = s.[Key]
WHEN MATCHED THEN UPDATE SET
    [ValueType] = s.[ValueType], [GroupName] = s.[GroupName], [Label] = s.[Label], [Description] = s.[Description],
    [IsPublic] = s.[IsPublic], [SortOrder] = s.[SortOrder]
WHEN NOT MATCHED THEN INSERT ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
    VALUES (s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder]);
GO

-- Seed/notifications.Templates_Admin.sql
-- Seed: alerts for the VIENTO team (Audience 3 = Admin). Insert-only: rows an admin has already edited are kept.
-- Channel 2 = Email goes to the admin inbox (setting support.adminInboxEmail); Channel 3 = In-app goes to every admin's bell.
-- admin.ticket.new  placeholders: {{ticketNumber}}, {{subject}}, {{category}}, {{requester}}, {{requesterType}}, {{contact}}, {{message}}, {{link}}
-- admin.contact.new placeholders: {{senderName}}, {{senderEmail}}, {{senderPhone}}, {{subject}}, {{message}}, {{link}}
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('admin.ticket.new', 2, 3, 'support', 1, N'New support ticket (admin email)', N'New ticket {{ticketNumber}}: {{subject}}',
     N'A new support ticket has been raised.

Ticket: {{ticketNumber}}
From: {{requester}} ({{requesterType}})
Contact: {{contact}}
Category: {{category}}
Subject: {{subject}}

{{message}}

Open the ticket in the admin panel: {{link}}', NULL),
    ('admin.ticket.new', 3, 3, 'support', 1, N'New support ticket (admin bell)', N'New ticket {{ticketNumber}}',
     N'{{requester}}: {{subject}}', NULL),

    ('admin.contact.new', 2, 3, 'support', 1, N'Contact us message (admin email)', N'Contact us: {{subject}}',
     N'A new message was sent from the Contact us page.

Name: {{senderName}}
Email: {{senderEmail}}
Phone: {{senderPhone}}
Subject: {{subject}}

{{message}}

Reply to the sender at {{senderEmail}}. All messages: {{link}}', NULL),
    ('admin.contact.new', 3, 3, 'support', 1, N'Contact us message (admin bell)', N'Message from {{senderName}}',
     N'{{subject}}', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO

PRINT N'--- Go-live clean-up ---';
GO

-- Upgrade/SocialLogin_RemoveDemoContent.sql
-- Removes the client-demo wording from an existing database (production go-live). Safe to run more than once:
-- only values still equal to the old demo defaults are changed, so anything an admin has already edited is kept.
SET NOCOUNT ON;

-- Settings: the "Client demo" notice, the demo footer note and the placeholder contact details.
DELETE FROM [content].[PlatformSettings] WHERE [Key] = 'store.demoNotice';
UPDATE [content].[PlatformSettings] SET [Value] = N'', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] = 'store.footerNote' AND [Value] = N'Client demonstration website. No real transactions are processed.';
UPDATE [content].[PlatformSettings] SET [Value] = N'admin@vientobazar.com', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] IN ('support.email', 'ops.alertEmail') AND [Value] LIKE N'%@vientodemo.com';
UPDATE [content].[PlatformSettings] SET [Value] = N'', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] = 'support.phone' AND [Value] = N'+91 90000 00000 (demo)';

-- CMS pages: the "Sample ... prepared for the demo" banner and the demo / test-environment paragraphs of the Terms.
UPDATE [content].[CmsPages]
SET [Body] = REPLACE(REPLACE([Body],
        N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10), N''),
        N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10), N''),
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Body] LIKE N'%prepared for the demo%';
UPDATE [content].[CmsPages]
SET [Body] = REPLACE(REPLACE([Body],
        N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(10) + CHAR(10), N''),
        N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(10) + CHAR(10), N''),
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Body] LIKE N'%prepared for the demo%';

UPDATE [content].[CmsPages]
SET [Body] = N'## Orders
An order is confirmed once you receive the order confirmation by SMS or email. A seller may cancel an order if an item is unavailable; any amount you paid is then refunded to the original payment method.

## Product information
Product descriptions, images and specifications are provided by VIENTo and its sellers. If an item you receive does not match its description, you can request a return under our Returns policy.',
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Slug] = 'terms' AND [Body] LIKE N'%client demonstration%';

-- Home page: the sample testimonials are switched off (replace them with real reviews, then switch the block on).
UPDATE [content].[HomeSections]
SET [IsActive] = 0, [SourceRule] = NULL, [Subtitle] = NULL, [UpdatedAt] = SYSUTCDATETIME()
WHERE [Type] = 'testimonials' AND [SourceRule] LIKE N'%"demo"%';

-- Official store contact email.
UPDATE [people].[Persons] SET [Email] = N'admin@vientobazar.com' WHERE [Email] = N'store@vientodemo.com';
UPDATE [sellers].[Sellers] SET [SupportEmail] = N'admin@vientobazar.com' WHERE [SupportEmail] = N'store@vientodemo.com';
GO

PRINT N'Social login deploy finished.';
GO
