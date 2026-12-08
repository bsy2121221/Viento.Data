-- The audit log viewer, newest first. Filters: @UserId, @EntityType, @EntityId, @Action (contains), @From / @To (UTC,
-- @To exclusive), @FailedOnly (StatusCode >= 400), @Search (user name, action, entity id or correlation id).
CREATE OR ALTER PROCEDURE [audit].[usp_Audit_List]
    @UserId     BIGINT         = NULL,
    @EntityType VARCHAR (60)   = NULL,
    @EntityId   VARCHAR (60)   = NULL,
    @Action     VARCHAR (100)  = NULL,
    @From       DATETIME2 (3)  = NULL,
    @To         DATETIME2 (3)  = NULL,
    @FailedOnly BIT            = 0,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 50,
    @SortBy     VARCHAR (20)   = NULL,
    @SortDir    VARCHAR (4)    = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;
    DECLARE @ActionPattern VARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Action)), '') IS NULL THEN NULL
                                                ELSE '%' + REPLACE(REPLACE(LTRIM(RTRIM(@Action)), '[', '[[]'), '%', '[%]') + '%' END;
    DECLARE @Asc BIT = CASE WHEN LOWER(@SortDir) = 'asc' THEN 1 ELSE 0 END;

    SELECT a.[Id], a.[UserId], a.[UserName], a.[Action], a.[EntityType], a.[EntityId], a.[OldValues], a.[NewValues], a.[StatusCode],
           a.[CorrelationId], a.[At]
    FROM [audit].[AuditLog] a
    WHERE (@UserId IS NULL OR a.[UserId] = @UserId)
      AND (@EntityType IS NULL OR a.[EntityType] = @EntityType)
      AND (@EntityId IS NULL OR a.[EntityId] = @EntityId)
      AND (@ActionPattern IS NULL OR a.[Action] LIKE @ActionPattern)
      AND (@From IS NULL OR a.[At] >= @From)
      AND (@To IS NULL OR a.[At] < @To)
      AND (@FailedOnly = 0 OR a.[StatusCode] >= 400)
      AND (@Pattern IS NULL OR a.[UserName] LIKE @Pattern OR a.[Action] LIKE @Pattern OR a.[EntityId] LIKE @Pattern
           OR a.[CorrelationId] LIKE @Pattern)
    ORDER BY
        CASE WHEN @Asc = 1 THEN a.[Id] END ASC,
        CASE WHEN @Asc = 0 THEN a.[Id] END DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*) AS [TotalCount]
    FROM [audit].[AuditLog] a
    WHERE (@UserId IS NULL OR a.[UserId] = @UserId)
      AND (@EntityType IS NULL OR a.[EntityType] = @EntityType)
      AND (@EntityId IS NULL OR a.[EntityId] = @EntityId)
      AND (@ActionPattern IS NULL OR a.[Action] LIKE @ActionPattern)
      AND (@From IS NULL OR a.[At] >= @From)
      AND (@To IS NULL OR a.[At] < @To)
      AND (@FailedOnly = 0 OR a.[StatusCode] >= 400)
      AND (@Pattern IS NULL OR a.[UserName] LIKE @Pattern OR a.[Action] LIKE @Pattern OR a.[EntityId] LIKE @Pattern
           OR a.[CorrelationId] LIKE @Pattern);
END
GO
