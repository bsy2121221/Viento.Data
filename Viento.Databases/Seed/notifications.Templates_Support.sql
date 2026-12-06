-- Seed (Phase 6): notification templates for support tickets. Insert-only: rows an admin has already edited are kept.
-- Channel: 1 = SMS, 2 = Email, 3 = In-app. Audience 1 = Buyer is also used for sellers' tickets (the requester).
-- Placeholders: {{name}}, {{link}}, {{ticketNumber}}, {{subject}}, {{message}} (the start of the support reply).
-- DltTemplateId is NULL until the SMS texts are registered on the DLT portal; the SMS text must then match exactly.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('ticket.created', 1, 1, 'support', 1, N'Ticket raised (SMS)', NULL,
     N'VIENTO: We have received your support request {{ticketNumber}}. Our team will reply within 24 hours.', NULL),
    ('ticket.created', 2, 1, 'support', 1, N'Ticket raised (email)', N'We received your request {{ticketNumber}}',
     N'Hello {{name}},

Thank you for contacting VIENTO Support. Your request {{ticketNumber}} ("{{subject}}") has been received and our team will reply within 24 hours.

You can follow the conversation and add details here: {{link}}', NULL),
    ('ticket.created', 3, 1, 'support', 1, N'Ticket raised (in-app)', N'Request {{ticketNumber}} received',
     N'We have received your request "{{subject}}". Our team will reply within 24 hours.', NULL),

    ('ticket.replied', 1, 1, 'support', 0, N'Support replied (SMS)', NULL,
     N'VIENTO: Our support team has replied to your request {{ticketNumber}}. Open My tickets to read the reply.', NULL),
    ('ticket.replied', 2, 1, 'support', 0, N'Support replied (email)', N'Reply to your request {{ticketNumber}}',
     N'Hello {{name}},

Our support team has replied to your request {{ticketNumber}} ("{{subject}}"):

{{message}}

Read the full reply and respond here: {{link}}', NULL),
    ('ticket.replied', 3, 1, 'support', 0, N'Support replied (in-app)', N'New reply on {{ticketNumber}}',
     N'{{message}}', NULL),

    ('ticket.resolved', 1, 1, 'support', 0, N'Ticket resolved (SMS)', NULL,
     N'VIENTO: Your support request {{ticketNumber}} is resolved. Reply in My tickets if you still need help.', NULL),
    ('ticket.resolved', 2, 1, 'support', 0, N'Ticket resolved (email)', N'Your request {{ticketNumber}} is resolved',
     N'Hello {{name}},

We have marked your request {{ticketNumber}} ("{{subject}}") as resolved.

{{message}}

If you still need help, just reply here within 7 days and the ticket will open again: {{link}}', NULL),
    ('ticket.resolved', 3, 1, 'support', 0, N'Ticket resolved (in-app)', N'{{ticketNumber}} resolved',
     N'Your request "{{subject}}" is resolved. Reply if you still need help.', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO
