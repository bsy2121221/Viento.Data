-- Records a new OTP (hash only) after enforcing send limits:
--   * resend cooldown per mobile + purpose (default 30 s)
--   * max sends per mobile per hour (default 5)
--   * max sends per IP per hour (default 20)
-- Any earlier unused OTP for the same mobile + purpose is superseded, so only the latest one works.
CREATE OR ALTER PROCEDURE [identity].[usp_Otp_Create]
    @Id                  UNIQUEIDENTIFIER,
    @MobileE164          VARCHAR (16),
    @Purpose             TINYINT,
    @UserId              BIGINT        = NULL,
    @OtpHash             CHAR (64),
    @IpHash              CHAR (64)     = NULL,
    @TtlSeconds          INT           = 300,
    @MaxAttempts         TINYINT       = 5,
    @CooldownSeconds     INT           = 30,
    @MaxPerMobilePerHour INT           = 5,
    @MaxPerIpPerHour     INT           = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now DATETIME2 (3) = SYSUTCDATETIME();
    DECLARE @HourAgo DATETIME2 (3) = DATEADD(HOUR, -1, @Now);
    DECLARE @LastSentAt DATETIME2 (3);
    DECLARE @Resource NVARCHAR (100) = N'otp:' + @MobileE164;

    BEGIN TRAN;

    -- Serialise sends for the same mobile so two parallel requests cannot both pass the limits.
    EXEC sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 5000;

    SELECT @LastSentAt = MAX([CreatedAt])
    FROM [identity].[OtpRequests]
    WHERE [MobileE164] = @MobileE164 AND [Purpose] = @Purpose AND [CreatedAt] >= @HourAgo;

    IF @LastSentAt IS NOT NULL AND DATEDIFF(SECOND, @LastSentAt, @Now) < @CooldownSeconds
    BEGIN
        DECLARE @Wait INT = @CooldownSeconds - DATEDIFF(SECOND, @LastSentAt, @Now);
        DECLARE @CooldownMsg NVARCHAR (200) = CONCAT(N'Identity.OtpCooldown|Please wait ', @Wait, N' seconds before requesting a new OTP.');
        THROW 51429, @CooldownMsg, 1;
    END

    IF (SELECT COUNT(*) FROM [identity].[OtpRequests] WHERE [MobileE164] = @MobileE164 AND [CreatedAt] >= @HourAgo) >= @MaxPerMobilePerHour
        THROW 51429, N'Identity.OtpLimitMobile|Too many OTP requests for this number. Please try again after an hour.', 1;

    IF @IpHash IS NOT NULL
       AND (SELECT COUNT(*) FROM [identity].[OtpRequests] WHERE [IpHash] = @IpHash AND [CreatedAt] >= @HourAgo) >= @MaxPerIpPerHour
        THROW 51429, N'Identity.OtpLimitIp|Too many OTP requests from your network. Please try again later.', 1;

    UPDATE [identity].[OtpRequests]
    SET [SupersededAt] = @Now
    WHERE [MobileE164] = @MobileE164
      AND [Purpose] = @Purpose
      AND [ConsumedAt] IS NULL
      AND [SupersededAt] IS NULL
      AND [ExpiresAt] > @Now;

    INSERT INTO [identity].[OtpRequests]
        ([Id], [MobileE164], [Purpose], [UserId], [OtpHash], [ExpiresAt], [MaxAttempts], [IpHash], [CreatedAt])
    VALUES
        (@Id, @MobileE164, @Purpose, @UserId, @OtpHash, DATEADD(SECOND, @TtlSeconds, @Now), @MaxAttempts, @IpHash, @Now);

    COMMIT;

    SELECT
        @Id                                AS [RequestId],
        DATEADD(SECOND, @TtlSeconds, @Now) AS [ExpiresAt],
        @CooldownSeconds                   AS [ResendAfterSeconds];
END
GO
