-- Admin: SMS (@Channel 1) or email (@Channel 2) delivery log, newest first. Filters: @Status, @TemplateCode,
-- @UserId, @Search (masked recipient, text or subject), @From/@To (UTC).
CREATE OR ALTER PROCEDURE [notifications].[usp_DeliveryLog_List]
    @Channel      TINYINT,
    @Status       TINYINT        = NULL,
    @TemplateCode VARCHAR (60)   = NULL,
    @UserId       BIGINT         = NULL,
    @Search       NVARCHAR (100) = NULL,
    @From         DATETIME2 (3)  = NULL,
    @To           DATETIME2 (3)  = NULL,
    @PageNumber   INT            = 1,
    @PageSize     INT            = 20,
    @SortBy       VARCHAR (20)   = NULL,
    @SortDir      VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;

    IF @Channel = 1
    BEGIN
        SELECT l.[Id], CAST(1 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[MobileMasked] AS [Recipient],
               CAST(NULL AS NVARCHAR (200)) AS [Subject], l.[Body], l.[DltTemplateId], l.[Status], l.[Error], l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[SmsLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[MobileMasked] LIKE @Pattern OR l.[Body] LIKE @Pattern);
    END
    ELSE
    BEGIN
        SELECT l.[Id], CAST(2 AS TINYINT) AS [Channel], l.[UserId], l.[TemplateCode], l.[EmailMasked] AS [Recipient],
               l.[Subject], CAST(NULL AS NVARCHAR (1000)) AS [Body], CAST(NULL AS VARCHAR (30)) AS [DltTemplateId], l.[Status], l.[Error],
               l.[CreatedAt], l.[CompletedAt]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern)
        ORDER BY l.[Id] DESC
        OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

        SELECT COUNT(*) AS [TotalCount]
        FROM [notifications].[EmailLogs] l
        WHERE (@Status IS NULL OR l.[Status] = @Status)
          AND (@TemplateCode IS NULL OR l.[TemplateCode] = @TemplateCode)
          AND (@UserId IS NULL OR l.[UserId] = @UserId)
          AND (@From IS NULL OR l.[CreatedAt] >= @From)
          AND (@To IS NULL OR l.[CreatedAt] < @To)
          AND (@Pattern IS NULL OR l.[EmailMasked] LIKE @Pattern OR l.[Subject] LIKE @Pattern);
    END
END
GO
