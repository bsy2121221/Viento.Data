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
