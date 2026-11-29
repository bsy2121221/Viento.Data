-- Replaces the attributes mapped directly to a category. @AttributeIds: Ordinal = display order.
-- @RequiredIds: the subset that sellers must fill in.
CREATE OR ALTER PROCEDURE [catalog].[usp_CategoryAttribute_Set]
    @CategoryId   INT,
    @AttributeIds [catalog].[IdListTvp] READONLY,
    @RequiredIds  [catalog].[IdListTvp] READONLY,
    @UserId       BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM [catalog].[Categories] WHERE [Id] = @CategoryId)
        THROW 53404, N'Catalog.CategoryNotFound|Category not found.', 1;

    IF EXISTS (SELECT 1 FROM @AttributeIds i LEFT JOIN [catalog].[Attributes] a ON a.[Id] = i.[Id] WHERE a.[Id] IS NULL)
        THROW 53400, N'Catalog.AttributeNotFound|One of the attributes was not found.', 1;

    IF EXISTS (SELECT 1 FROM @RequiredIds r WHERE NOT EXISTS (SELECT 1 FROM @AttributeIds i WHERE i.[Id] = r.[Id]))
        THROW 53400, N'Catalog.RequiredNotMapped|A required attribute must also be selected.', 1;

    BEGIN TRAN;

    DELETE FROM [catalog].[CategoryAttributes] WHERE [CategoryId] = @CategoryId;

    INSERT INTO [catalog].[CategoryAttributes] ([CategoryId], [AttributeId], [IsRequired], [SortOrder])
    SELECT @CategoryId, i.[Id],
           CASE WHEN EXISTS (SELECT 1 FROM @RequiredIds r WHERE r.[Id] = i.[Id]) THEN 1 ELSE 0 END,
           i.[Ordinal]
    FROM @AttributeIds i;

    UPDATE [catalog].[Categories] SET [UpdatedAt] = SYSUTCDATETIME(), [UpdatedBy] = @UserId WHERE [Id] = @CategoryId;

    COMMIT;
END
GO
