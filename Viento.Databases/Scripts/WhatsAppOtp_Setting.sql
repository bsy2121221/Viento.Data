-- Adds the admin setting "Send login / sign-up OTP on WhatsApp" (content.PlatformSettings, key otp.whatsappEnabled).
-- Safe to re-run: an existing value saved by an admin is kept. Run on the Viento database after Phase 7.
SET NOCOUNT ON;
MERGE [content].[PlatformSettings] AS t
USING (VALUES
    ('otp.whatsappEnabled', N'false', 'bool', 'login', N'Send login / sign-up OTP on WhatsApp',
     N'On: OTP codes go to the user''s WhatsApp (Meta Cloud API). Off: OTP goes by SMS. Switch off once the SMS DLT template is approved.', 0, 10)
) AS s ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
ON t.[Key] = s.[Key]
WHEN MATCHED THEN UPDATE SET
    [ValueType] = s.[ValueType], [GroupName] = s.[GroupName], [Label] = s.[Label], [Description] = s.[Description],
    [IsPublic] = s.[IsPublic], [SortOrder] = s.[SortOrder]
WHEN NOT MATCHED THEN INSERT ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
    VALUES (s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder]);
GO

-- Emergency switch (if WhatsApp breaks and the admin cannot log in to turn it off):
-- UPDATE [content].[PlatformSettings] SET [Value] = N'false' WHERE [Key] = 'otp.whatsappEnabled';
