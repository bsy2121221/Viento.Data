-- Puts the sections of a page in the order of @SectionIds (Ordinal): SortOrder becomes 10, 20, 30 ...
-- Every section of the page must be listed exactly once.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Reorder]
    @Page       VARCHAR (30) = 'home',
    @SectionIds [catalog].[IdListTvp] READONLY,
    @UserId     BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @PageCount INT = (SELECT COUNT(*) FROM [content].[HomeSections] WITH (UPDLOCK, HOLDLOCK) WHERE [Page] = @Page);
    DECLARE @Matched INT = (SELECT COUNT(*) FROM @SectionIds l JOIN [content].[HomeSections] s ON s.[Id] = l.[Id] AND s.[Page] = @Page);

    IF @Matched <> @PageCount OR (SELECT COUNT(*) FROM @SectionIds) <> @PageCount
        THROW 64409, N'Content.ReorderMismatch|The list of sections has changed. Reload and try again.', 1;

    UPDATE s
    SET [SortOrder] = o.[Position] * 10, [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId
    FROM [content].[HomeSections] s
    JOIN (SELECT [Id], ROW_NUMBER() OVER (ORDER BY [Ordinal], [Id]) AS [Position] FROM @SectionIds) o ON o.[Id] = s.[Id];

    COMMIT;
END
GO
