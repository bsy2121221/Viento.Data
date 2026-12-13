-- Seed: alerts for the VIENTO team (Audience 3 = Admin). Insert-only: rows an admin has already edited are kept.
-- Channel 2 = Email goes to the admin inbox (setting support.adminInboxEmail); Channel 3 = In-app goes to every admin's bell.
-- admin.ticket.new  placeholders: {{ticketNumber}}, {{subject}}, {{category}}, {{requester}}, {{requesterType}}, {{contact}}, {{message}}, {{link}}
-- admin.contact.new placeholders: {{senderName}}, {{senderEmail}}, {{senderPhone}}, {{subject}}, {{message}}, {{link}}
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('admin.ticket.new', 2, 3, 'support', 1, N'New support ticket (admin email)', N'New ticket {{ticketNumber}}: {{subject}}',
     N'A new support ticket has been raised.

Ticket: {{ticketNumber}}
From: {{requester}} ({{requesterType}})
Contact: {{contact}}
Category: {{category}}
Subject: {{subject}}

{{message}}

Open the ticket in the admin panel: {{link}}', NULL),
    ('admin.ticket.new', 3, 3, 'support', 1, N'New support ticket (admin bell)', N'New ticket {{ticketNumber}}',
     N'{{requester}}: {{subject}}', NULL),

    ('admin.contact.new', 2, 3, 'support', 1, N'Contact us message (admin email)', N'Contact us: {{subject}}',
     N'A new message was sent from the Contact us page.

Name: {{senderName}}
Email: {{senderEmail}}
Phone: {{senderPhone}}
Subject: {{subject}}

{{message}}

Reply to the sender at {{senderEmail}}. All messages: {{link}}', NULL),
    ('admin.contact.new', 3, 3, 'support', 1, N'Contact us message (admin bell)', N'Message from {{senderName}}',
     N'{{subject}}', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO
