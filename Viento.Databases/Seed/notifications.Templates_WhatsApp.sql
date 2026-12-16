-- Seed (WhatsApp notifications): one WhatsApp (Channel 4) template for every code that has an SMS template, copied
-- from the SMS row (same audience, category and essential flag). Admin alerts (admin.*) get none.
-- The body is only a readable preview for the admin screen and the WhatsApp log: what is actually sent is the Meta
-- template named in appsettings WhatsApp:Meta:NotificationTemplates:<code> with its ordered bodyParameters. A code
-- without that mapping is skipped, so these rows are harmless until the Meta templates are approved and configured.
-- Insert-only: a template an admin has already edited is never overwritten when the script runs again.
MERGE [notifications].[NotificationTemplates] AS t
USING (
    SELECT s.[Code], CAST(4 AS TINYINT) AS [Channel], s.[Audience], s.[Category], s.[IsTransactional],
           LEFT(REPLACE(s.[Name], N'(SMS)', N'(WhatsApp)'), 150) AS [Name],
           CASE WHEN s.[Body] LIKE N'VIENTO: %' THEN STUFF(s.[Body], 1, 8, N'') ELSE s.[Body] END AS [Body]
    FROM [notifications].[NotificationTemplates] s
    WHERE s.[Channel] = 1 AND s.[Code] NOT LIKE 'admin.%'
) AS src
ON t.[Code] = src.[Code] AND t.[Channel] = src.[Channel]
WHEN NOT MATCHED BY TARGET THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
    VALUES (src.[Code], src.[Channel], src.[Audience], src.[Category], src.[IsTransactional], src.[Name], NULL, src.[Body]);
GO
