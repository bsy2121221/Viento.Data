-- Creates an admin account (email + password + mobile for the login OTP). Used by the first-run
-- SuperAdmin bootstrap and by SuperAdmins creating other admins.
CREATE OR ALTER PROCEDURE [identity].[usp_User_CreateAdmin]
    @Email        NVARCHAR (256),
    @MobileE164   VARCHAR (16),
    @PasswordHash VARCHAR (100),
    @PersonId     BIGINT       = NULL,
    @RoleName     VARCHAR (50) = 'Admin',
    @CreatedBy    BIGINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);

    IF @RoleName NOT IN ('Admin', 'SuperAdmin') OR @RoleId IS NULL
        THROW 51400, N'Identity.InvalidAdminRole|Role must be Admin or SuperAdmin.', 1;

    BEGIN TRAN;

    IF EXISTS (SELECT 1 FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK) WHERE [Email] = @Email)
        THROW 51409, N'Identity.EmailTaken|An account with this email already exists.', 1;

    IF EXISTS (SELECT 1 FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK) WHERE [MobileE164] = @MobileE164)
        THROW 51409, N'Identity.MobileTaken|This mobile number is already registered to another account.', 1;

    INSERT INTO [identity].[Users]
        ([PersonId], [MobileE164], [MobileVerifiedAt], [Email], [EmailVerifiedAt], [PasswordHash], [Status], [CreatedAt], [CreatedBy])
    VALUES
        (@PersonId, @MobileE164, @Now, @Email, @Now, @PasswordHash, 1, @Now, @CreatedBy);

    DECLARE @UserId BIGINT = SCOPE_IDENTITY();

    INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt], [CreatedBy])
    VALUES (@UserId, @RoleId, @Now, @CreatedBy);

    COMMIT;

    SELECT @UserId AS [UserId];
END
GO
