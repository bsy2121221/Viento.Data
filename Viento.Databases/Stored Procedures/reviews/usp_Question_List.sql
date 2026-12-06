-- Questions for the seller panel (@SellerId: questions on that seller's products) or the admin (all), newest first.
-- @Unanswered = 1: only questions without a published answer. @Status: 1 published, 2 hidden (NULL = both).
-- @Search matches the product name, the question or the asker. Every answer (hidden too) is returned.
-- Results: 1 questions of the page, 2 TotalCount, 3 answers of those questions.
CREATE OR ALTER PROCEDURE [reviews].[usp_Question_List]
    @SellerId   BIGINT         = NULL,
    @ProductId  BIGINT         = NULL,
    @Unanswered BIT            = 0,
    @Status     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @Desc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 0 ELSE 1 END;
    DECLARE @Page TABLE ([Id] BIGINT PRIMARY KEY, [Ordinal] INT);

    INSERT INTO @Page ([Id], [Ordinal])
    SELECT q.[Id], ROW_NUMBER() OVER (ORDER BY
               CASE WHEN @Desc = 0 THEN q.[CreatedAt] END ASC,
               CASE WHEN @Desc = 1 THEN q.[CreatedAt] END DESC, q.[Id] DESC)
    FROM [reviews].[ProductQuestions] q
    WHERE (@SellerId IS NULL OR q.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR q.[ProductId] = @ProductId)
      AND (ISNULL(@Unanswered, 0) = 0 OR q.[AnswerCount] = 0)
      AND (@Status IS NULL OR q.[Status] = @Status)
      AND (@Pattern IS NULL OR q.[ProductName] LIKE @Pattern OR q.[Question] LIKE @Pattern OR q.[AskerName] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Desc = 0 THEN q.[CreatedAt] END ASC,
        CASE WHEN @Desc = 1 THEN q.[CreatedAt] END DESC, q.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT q.[Id], q.[ProductId], q.[ProductName], q.[ProductSlug], q.[SellerId], q.[UserId], q.[AskerName], q.[Question], q.[Status],
           q.[AnswerCount], q.[LastAnsweredAt], q.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductQuestions] q ON q.[Id] = p.[Id]
    ORDER BY p.[Ordinal];

    SELECT COUNT(*) AS [TotalCount]
    FROM [reviews].[ProductQuestions] q
    WHERE (@SellerId IS NULL OR q.[SellerId] = @SellerId)
      AND (@ProductId IS NULL OR q.[ProductId] = @ProductId)
      AND (ISNULL(@Unanswered, 0) = 0 OR q.[AnswerCount] = 0)
      AND (@Status IS NULL OR q.[Status] = @Status)
      AND (@Pattern IS NULL OR q.[ProductName] LIKE @Pattern OR q.[Question] LIKE @Pattern OR q.[AskerName] LIKE @Pattern);

    SELECT a.[Id], a.[QuestionId], a.[AuthorType], a.[AuthorName], a.[Answer], a.[Status], a.[CreatedAt]
    FROM @Page p
    JOIN [reviews].[ProductAnswers] a ON a.[QuestionId] = p.[Id]
    ORDER BY a.[QuestionId], a.[CreatedAt];
END
GO
