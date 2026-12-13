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
