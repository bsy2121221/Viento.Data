-- Templates for the admin screen (about 100 rows, not paged). Filters: @Channel, @Audience, @Category,
-- @Search (code, name or text).
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_List]
    @Channel  TINYINT        = NULL,
    @Audience TINYINT        = NULL,
    @Category VARCHAR (20)   = NULL,
    @Search   NVARCHAR (100) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Pattern NVARCHAR (110) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
                                           ELSE N'%' + REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]') + N'%' END;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId],
           [IsActive], [CreatedAt], [UpdatedAt], [RowVer]
    FROM [notifications].[NotificationTemplates]
    WHERE (@Channel IS NULL OR [Channel] = @Channel)
      AND (@Audience IS NULL OR [Audience] = @Audience)
      AND (@Category IS NULL OR [Category] = @Category)
      AND (@Pattern IS NULL OR [Code] LIKE @Pattern OR [Name] LIKE @Pattern OR [Body] LIKE @Pattern OR [Subject] LIKE @Pattern)
    ORDER BY [Code], [Channel];
END
GO
