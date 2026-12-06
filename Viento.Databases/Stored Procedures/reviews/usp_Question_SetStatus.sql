-- Admin: hides (2) or re-publishes (1) a question.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_SetStatus]
    @QuestionId BIGINT,
    @Status     TINYINT,
    @ByUserId   BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (1, 2)
        THROW 61400, N'Reviews.InvalidStatus|Publish or hide the question.', 1;

    UPDATE [reviews].[ProductQuestions]
    SET [Status] = @Status, [ModeratedBy] = @ByUserId, [ModeratedAt] = SYSUTCDATETIME()
    WHERE [Id] = @QuestionId;

    IF @@ROWCOUNT = 0
        THROW 61404, N'Reviews.QuestionNotFound|Question not found.', 1;
END
GO
