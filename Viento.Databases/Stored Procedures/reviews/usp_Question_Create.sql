-- A signed-in customer asks a question about a live product (the API checks the product and passes the snapshots).
-- Published at once. Limit: 10 questions per user in 24 hours.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_Create]
    @ProductId   BIGINT,
    @SellerId    BIGINT,
    @UserId      BIGINT,
    @AskerName   NVARCHAR (60),
    @ProductName NVARCHAR (200),
    @ProductSlug VARCHAR (160) = NULL,
    @Question    NVARCHAR (500)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Question = NULLIF(LTRIM(RTRIM(@Question)), N'');
    IF @Question IS NULL OR LEN(@Question) < 10
        THROW 61400, N'Reviews.QuestionTooShort|Write your question in at least 10 characters.', 1;

    IF (SELECT COUNT(*) FROM [reviews].[ProductQuestions]
        WHERE [UserId] = @UserId AND [CreatedAt] > DATEADD(HOUR, -24, SYSUTCDATETIME())) >= 10
        THROW 61429, N'Reviews.TooManyQuestions|You have asked many questions today. Please try again tomorrow.', 1;

    INSERT INTO [reviews].[ProductQuestions] ([ProductId], [SellerId], [UserId], [AskerName], [ProductName], [ProductSlug], [Question])
    VALUES (@ProductId, @SellerId, @UserId, @AskerName, @ProductName, @ProductSlug, @Question);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT) AS [QuestionId];
END
GO
