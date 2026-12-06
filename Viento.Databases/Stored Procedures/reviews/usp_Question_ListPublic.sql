-- Published questions of a product, answered ones first, then newest. Only published answers are returned.
-- Results: 1 questions of the page, 2 TotalCount, 3 answers of those questions (oldest first).
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_ListPublic]
    @ProductId  BIGINT,
    @PageNumber INT          = 1,
    @PageSize   INT          = 10,
    @SortBy     VARCHAR (20) = NULL,
    @SortDir    VARCHAR (4)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT q.[Id], ROW_NUMBER() OVER (ORDER BY CASE WHEN q.[AnswerCount] > 0 THEN 0 ELSE 1 END, q.[CreatedAt] DESC, q.[Id] DESC)
    FROM [reviews].[ProductQuestions] q
    WHERE q.[ProductId] = @ProductId AND q.[Status] = 1
    ORDER BY CASE WHEN q.[AnswerCount] > 0 THEN 0 ELSE 1 END, q.[CreatedAt] DESC, q.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT q.[Id], q.[ProductId], q.[ProductName], q.[ProductSlug], q.[SellerId], q.[UserId], q.[AskerName], q.[Question], q.[Status],
           q.[AnswerCount], q.[LastAnsweredAt], q.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductQuestions] q ON q.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[ProductQuestions] q
    WHERE q.[ProductId] = @ProductId AND q.[Status] = 1;

    SELECT a.[Id], a.[QuestionId], a.[AuthorType], a.[AuthorName], a.[Answer], a.[Status], a.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductAnswers] a ON a.[QuestionId] = p.[Id]
    WHERE a.[Status] = 1
    ORDER BY a.[QuestionId], a.[CreatedAt];
END
GO
