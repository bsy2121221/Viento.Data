-- Answers a published question. Seller: @SellerId must be the product's seller (AuthorType 1). Admin: @SellerId NULL
-- (AuthorType 2, shown as "VIENTO"). Returns what the API needs to notify the asker.
CREATE OR ALTER PROCEDURE [reviews].[usp_Answer_Create]
    @QuestionId BIGINT,
    @UserId     BIGINT,
    @SellerId   BIGINT         = NULL,
    @AuthorName NVARCHAR (150),
    @Answer     NVARCHAR (1000)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Answer = NULLIF(LTRIM(RTRIM(@Answer)), N'');
    IF @Answer IS NULL OR LEN(@Answer) < 2
        THROW 61400, N'Reviews.AnswerRequired|Write an answer.', 1;

    DECLARE @QuestionSellerId BIGINT, @QuestionStatus TINYINT, @Now DATETIME2 (3) = SYSUTCDATETIME(), @AnswerId BIGINT;

    BEGIN TRAN;

    SELECT @QuestionSellerId = [SellerId], @QuestionStatus = [Status]
    FROM [reviews].[ProductQuestions] WITH (UPDLOCK, HOLDLOCK)
    WHERE [Id] = @QuestionId;

    IF @QuestionSellerId IS NULL OR (@SellerId IS NOT NULL AND @SellerId <> @QuestionSellerId)
        THROW 61404, N'Reviews.QuestionNotFound|Question not found.', 1;
    IF @QuestionStatus <> 1
        THROW 61409, N'Reviews.QuestionHidden|This question has been hidden and cannot be answered.', 1;

    INSERT INTO [reviews].[ProductAnswers] ([QuestionId], [UserId], [SellerId], [AuthorType], [AuthorName], [Answer], [CreatedAt])
    VALUES (@QuestionId, @UserId, @SellerId, CASE WHEN @SellerId IS NULL THEN 2 ELSE 1 END, @AuthorName, @Answer, @Now);
    SET @AnswerId = SCOPE_IDENTITY();

    UPDATE [reviews].[ProductQuestions]
    SET [AnswerCount] = [AnswerCount] + 1, [LastAnsweredAt] = @Now
    WHERE [Id] = @QuestionId;

    COMMIT;

    SELECT @AnswerId AS [AnswerId], q.[Id] AS [QuestionId], q.[UserId] AS [AskerUserId], q.[AskerName], q.[ProductId], q.[ProductName],
           q.[ProductSlug], q.[Question]
    FROM [reviews].[ProductQuestions] q
    WHERE q.[Id] = @QuestionId;
END
GO
