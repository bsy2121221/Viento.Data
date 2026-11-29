CREATE OR ALTER PROCEDURE [dbo].[usp_Outbox_MarkProcessed]
    @Id BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [dbo].[OutboxMessages]
    SET [Status]      = 2,
        [ProcessedAt] = SYSUTCDATETIME(),
        [LockedUntil] = NULL,
        [LastError]   = NULL
    WHERE [Id] = @Id;
END
GO
