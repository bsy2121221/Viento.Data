-- Admin: hides (2) or re-publishes (1) an answer, and recounts the question's published answers.
CREATE OR ALTER PROCEDURE [reviews].[usp_Answer_SetStatus]
    @AnswerId BIGINT,
    @Status   TINYINT,
    @ByUserId BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Status NOT IN (1, 2)
        THROW 61400, N'Reviews.InvalidStatus|Publish or hide the answer.', 1;

    DECLARE @QuestionId BIGINT;

    BEGIN TRAN;

    SELECT @QuestionId = [QuestionId] FROM [reviews].[ProductAnswers] WITH (UPDLOCK, HOLDLOCK) WHERE [Id] = @AnswerId;
    IF @QuestionId IS NULL
        THROW 61404, N'Reviews.AnswerNotFound|Answer not found.', 1;

    UPDATE [reviews].[ProductAnswers] SET [Status] = @Status, [UpdatedAt] = SYSUTCDATETIME() WHERE [Id] = @AnswerId;

    UPDATE q
    SET [AnswerCount] = (SELECT COUNT(*) FROM [reviews].[ProductAnswers] a WHERE a.[QuestionId] = q.[Id] AND a.[Status] = 1)
    FROM [reviews].[ProductQuestions] q
    WHERE q.[Id] = @QuestionId;

    COMMIT;
END
GO
