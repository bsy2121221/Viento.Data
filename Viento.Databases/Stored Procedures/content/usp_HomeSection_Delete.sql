-- Deletes a home section and its items.
CREATE OR ALTER PROCEDURE [content].[usp_HomeSection_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [content].[HomeSections] WHERE [Id] = @Id;

    IF @@ROWCOUNT = 0
        THROW 64404, N'Content.SectionNotFound|Home section not found.', 1;
END
GO
