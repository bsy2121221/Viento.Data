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
