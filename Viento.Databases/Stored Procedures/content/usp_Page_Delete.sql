-- Deletes a CMS page. System pages (linked from the footer) cannot be deleted; unpublish them instead.
CREATE OR ALTER PROCEDURE [content].[usp_Page_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @IsSystem BIT = (SELECT [IsSystem] FROM [content].[CmsPages] WHERE [Id] = @Id);

    IF @IsSystem IS NULL
        THROW 64404, N'Content.PageNotFound|Page not found.', 1;
    IF @IsSystem = 1
        THROW 64409, N'Content.SystemPage|This page is linked from the site and cannot be deleted. Unpublish it instead.', 1;

    DELETE FROM [content].[CmsPages] WHERE [Id] = @Id;
END
GO
