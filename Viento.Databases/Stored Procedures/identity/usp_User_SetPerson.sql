-- Links a person record to a user that has none yet (e.g. an admin created before having a profile).
CREATE OR ALTER PROCEDURE [identity].[usp_User_SetPerson]
    @UserId   BIGINT,
    @PersonId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [identity].[Users]
    SET [PersonId] = @PersonId, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Id] = @UserId AND [PersonId] IS NULL;

    IF @@ROWCOUNT = 0 AND NOT EXISTS (SELECT 1 FROM [identity].[Users] WHERE [Id] = @UserId)
        THROW 51404, N'Identity.UserNotFound|User not found.', 1;
END
GO
