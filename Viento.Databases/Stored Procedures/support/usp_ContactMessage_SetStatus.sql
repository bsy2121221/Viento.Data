-- Marks a contact-form message handled (2) or back to new (1). 65404 when it does not exist.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_SetStatus]
    @Id     BIGINT,
    @Status TINYINT,
    @By     BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 65400, N'Support.InvalidStatus|Choose new or handled.', 1;

    UPDATE [support].[ContactMessages]
    SET [Status]    = @Status,
        [HandledAt] = CASE WHEN @Status = 2 THEN SYSUTCDATETIME() END,
        [HandledBy] = CASE WHEN @Status = 2 THEN @By END
    WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 65404, N'Support.ContactMessageNotFound|Message not found.', 1;
END
GO
