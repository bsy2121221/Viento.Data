-- Seed (Phase 7): notification templates for seller payouts. Insert-only: rows an admin has already edited are kept.
-- Channel: 1 = SMS, 2 = Email, 3 = In-app. Audience 2 = Seller. Category 'account' (payouts are always sent).
-- Placeholders: {{name}}, {{link}}, {{settlementNumber}}, {{amount}} (e.g. "₹12,450.00"), {{utr}}, {{paidOn}},
-- {{periodTo}}, {{orderCount}} ("2 orders", "1 order" or "adjustments"), {{bankLast4}}.
-- DltTemplateId is NULL until the SMS texts are registered on the DLT portal; the SMS text must then match exactly.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    ('seller.payout.generated', 2, 2, 'account', 1, N'Payout scheduled (email)', N'Payout {{settlementNumber}} of {{amount}} is scheduled',
     N'Hello {{name}},

Your payout {{settlementNumber}} for {{orderCount}} up to {{periodTo}} has been generated.

Amount: {{amount}}
Bank account: ending {{bankLast4}}

We will transfer it within 2 working days and send you the bank reference. See the breakdown here: {{link}}', NULL),
    ('seller.payout.generated', 3, 2, 'account', 1, N'Payout scheduled (in-app)', N'Payout {{settlementNumber}} scheduled',
     N'{{amount}} for {{orderCount}} will be transferred to your account ending {{bankLast4}}.', NULL),

    ('seller.payout.paid', 1, 2, 'account', 1, N'Payout paid (SMS)', NULL,
     N'VIENTO: Payout {{settlementNumber}} of {{amount}} has been sent to your bank account ending {{bankLast4}}. UTR {{utr}}.', NULL),
    ('seller.payout.paid', 2, 2, 'account', 1, N'Payout paid (email)', N'Payout {{settlementNumber}} of {{amount}} sent',
     N'Hello {{name}},

We have transferred your payout {{settlementNumber}}.

Amount: {{amount}}
Paid on: {{paidOn}}
Bank account: ending {{bankLast4}}
Bank reference (UTR): {{utr}}

Download the statement from Payments in your seller panel: {{link}}', NULL),
    ('seller.payout.paid', 3, 2, 'account', 1, N'Payout paid (in-app)', N'Payout {{settlementNumber}} sent',
     N'{{amount}} sent to your account ending {{bankLast4}} on {{paidOn}}. UTR {{utr}}.', NULL)
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body], [DltTemplateId])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body], s.[DltTemplateId]);
GO
