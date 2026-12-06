-- Seed (Phase 6): notification templates for reviews and product questions. Insert-only, so texts edited by admins
-- are kept when the script runs again. Channel: 1 SMS, 2 Email, 3 In-app. Audience: 1 Buyer, 2 Seller.
-- Placeholders: {{name}}, {{link}} (always), {{productName}}, {{rating}}, {{reason}}, {{question}}, {{answer}}.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('review.published', 2, 1, 'reviews', 0, N'Review published (email)', N'Your review of {{productName}} is live',
     N'Hello {{name}},

Thank you for reviewing {{productName}}. Your {{rating}}-star review is now published and helps other shoppers decide.

See it here: {{link}}', NULL),
    ('review.published', 3, 1, 'reviews', 0, N'Review published (in-app)', N'Your review is live',
     N'Your {{rating}}-star review of {{productName}} has been published. Thank you!', NULL),

    ('review.rejected', 2, 1, 'reviews', 0, N'Review not published (email)', N'We could not publish your review of {{productName}}',
     N'Hello {{name}},

We could not publish your review of {{productName}}.
Reason: {{reason}}

You can edit the review and submit it again from My Reviews: {{link}}', NULL),
    ('review.rejected', 3, 1, 'reviews', 0, N'Review not published (in-app)', N'Review not published',
     N'Your review of {{productName}} was not published: {{reason}} Edit it and submit again.', NULL),

    ('question.answered', 1, 1, 'reviews', 0, N'Question answered (SMS)', NULL,
     N'VIENTO: Your question about {{productName}} has been answered. See the answer: {{link}}', NULL),
    ('question.answered', 2, 1, 'reviews', 0, N'Question answered (email)', N'Your question about {{productName}} has an answer',
     N'Hello {{name}},

You asked: "{{question}}"
Answer: {{answer}}

See all questions and answers: {{link}}', NULL),
    ('question.answered', 3, 1, 'reviews', 0, N'Question answered (in-app)', N'Your question was answered',
     N'{{productName}}: "{{answer}}"', NULL),

    ('seller.question.new', 1, 2, 'reviews', 0, N'New product question (seller SMS)', NULL,
     N'VIENTO Seller: A customer asked a question about {{productName}}. Please answer it in your seller panel.', NULL),
    ('seller.question.new', 2, 2, 'reviews', 0, N'New product question (seller email)', N'New question about {{productName}}',
     N'Hello {{name}},

A customer asked about {{productName}}:
"{{question}}"

Answers help customers buy with confidence. Reply from your seller panel: {{link}}', NULL),
    ('seller.question.new', 3, 2, 'reviews', 0, N'New product question (seller in-app)', N'New customer question',
     N'{{productName}}: "{{question}}"', NULL),

    ('seller.review.new', 2, 2, 'reviews', 0, N'New review (seller email)', N'New {{rating}}-star review for {{productName}}',
     N'Hello {{name}},

A customer gave {{productName}} {{rating}} stars. Read the review in your seller panel: {{link}}', NULL),
    ('seller.review.new', 3, 2, 'reviews', 0, N'New review (seller in-app)', N'New {{rating}}-star review',
     N'A customer reviewed {{productName}} ({{rating}} stars).', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO
