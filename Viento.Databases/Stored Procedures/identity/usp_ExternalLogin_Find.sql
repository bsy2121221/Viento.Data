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
