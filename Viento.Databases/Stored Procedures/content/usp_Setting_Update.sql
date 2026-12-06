-- Changes the value of an existing setting (keys are seeded, not created by admins). Checks @RowVer when it is given.
-- Returns the updated row.
CREATE OR ALTER PROCEDURE [content].[usp_Setting_Update]
    @Key    VARCHAR (80),
    @Value  NVARCHAR (2000),
    @RowVer BINARY (8) = NULL,
    @UserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @CurrentRowVer BINARY (8);
    SELECT @CurrentRowVer = [RowVer] FROM [content].[PlatformSettings] WITH (UPDLOCK, HOLDLOCK) WHERE [Key] = @Key;

    IF @CurrentRowVer IS NULL
        THROW 64404, N'Content.SettingNotFound|Setting not found.', 1;
    IF @RowVer IS NOT NULL AND @RowVer <> @CurrentRowVer
        THROW 64409, N'Content.Concurrency|This setting was changed by someone else. Reload and try again.', 1;

    UPDATE [content].[PlatformSettings]
    SET [Value] = @Value, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    WHERE [Key] = @Key;

    COMMIT;

    SELECT s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder],
           s.[UpdatedAt], s.[UpdatedBy], s.[RowVer]
    FROM [content].[PlatformSettings] s
    WHERE s.[Key] = @Key;
END
GO
