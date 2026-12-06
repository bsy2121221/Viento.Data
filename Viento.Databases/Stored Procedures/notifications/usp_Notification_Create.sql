-- Adds an in-app notification. A row with the same @DedupKey already existing is not an error (a re-delivered outbox
-- message): nothing is added. Returns Id (NULL when it was a duplicate).
CREATE OR ALTER PROCEDURE [notifications].[usp_Notification_Create]
    @UserId       BIGINT,
    @TemplateCode VARCHAR (60),
    @Category     VARCHAR (20),
    @Title        NVARCHAR (200),
    @Body         NVARCHAR (1000),
    @Link         NVARCHAR (400) = NULL,
    @DedupKey     VARCHAR (100)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @DedupKey IS NOT NULL AND EXISTS (SELECT 1 FROM [notifications].[Notifications] WHERE [DedupKey] = @DedupKey)
    BEGIN
        SELECT CAST(NULL AS BIGINT) AS [Id];
        RETURN;
    END

    BEGIN TRY
        INSERT INTO [notifications].[Notifications] ([UserId], [TemplateCode], [Category], [Title], [Body], [Link], [DedupKey])
        VALUES (@UserId, @TemplateCode, @Category, LEFT(@Title, 200), LEFT(@Body, 1000), @Link, @DedupKey);
        SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [Id];
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627) -- a concurrent insert with the same DedupKey won
            SELECT CAST(NULL AS BIGINT) AS [Id];
        ELSE
            THROW;
    END CATCH
END
GO
