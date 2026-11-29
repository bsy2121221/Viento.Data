CREATE OR ALTER PROCEDURE [identity].[usp_RefreshToken_Create]
    @UserId     BIGINT,
    @TokenHash  CHAR (64),
    @ExpiresAt  DATETIME2 (3),
    @DeviceInfo NVARCHAR (256) = NULL,
    @IpHash     CHAR (64)      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [identity].[RefreshTokens] ([UserId], [TokenHash], [ExpiresAt], [DeviceInfo], [IpHash])
    VALUES (@UserId, @TokenHash, @ExpiresAt, LEFT(@DeviceInfo, 256), @IpHash);
END
GO
