-- Called after a successful mobile OTP. Creates the user if the mobile is new, otherwise marks the
-- mobile verified. In both cases the user gets @RoleName (e.g. Customer) if they do not have it yet.
-- @PersonId is used only when the user is created or has no person yet.
CREATE OR ALTER PROCEDURE [identity].[usp_User_RegisterByMobile]
    @MobileE164 VARCHAR (16),
    @PersonId   BIGINT      = NULL,
    @RoleName   VARCHAR (50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @UserId BIGINT, @IsNew BIT = 0;
    DECLARE @RoleId TINYINT = (SELECT [Id] FROM [identity].[Roles] WHERE [Name] = @RoleName);

    IF @RoleId IS NULL
        THROW 51400, N'Identity.UnknownRole|Unknown role.', 1;

    BEGIN TRAN;

    SELECT @UserId = [Id]
    FROM [identity].[Users] WITH (UPDLOCK, HOLDLOCK)
    WHERE [MobileE164] = @MobileE164;

    IF @UserId IS NULL
    BEGIN
        INSERT INTO [identity].[Users] ([PersonId], [MobileE164], [MobileVerifiedAt], [Status], [CreatedAt])
        VALUES (@PersonId, @MobileE164, @Now, 1, @Now);

        SET @UserId = SCOPE_IDENTITY();
        SET @IsNew = 1;
    END
    ELSE
    BEGIN
        UPDATE [identity].[Users]
        SET [MobileVerifiedAt] = ISNULL([MobileVerifiedAt], @Now),
            [PersonId]         = ISNULL([PersonId], @PersonId),
            [UpdatedAt]        = @Now
        WHERE [Id] = @UserId;
    END

    IF NOT EXISTS (SELECT 1 FROM [identity].[UserRoles] WHERE [UserId] = @UserId AND [RoleId] = @RoleId)
        INSERT INTO [identity].[UserRoles] ([UserId], [RoleId], [CreatedAt]) VALUES (@UserId, @RoleId, @Now);

    COMMIT;

    SELECT @UserId AS [UserId], @IsNew AS [IsNew];
END
GO
