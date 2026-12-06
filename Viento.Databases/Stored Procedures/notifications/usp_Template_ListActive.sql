-- Every active template, for the API's template cache (refreshed every few minutes and after an admin edit).
CREATE OR ALTER PROCEDURE [notifications].[usp_Template_ListActive]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [Id], [Code], [Channel], [Audience], [Category], [IsTransactional], [Subject], [Body], [DltTemplateId]
    FROM [notifications].[NotificationTemplates]
    WHERE [IsActive] = 1;
END
GO
