-- Seed (Phase 6): platform settings the storefront used to hard-code. Safe to re-run: a missing key is added with its
-- default value; existing keys keep the value an admin saved (only the label, description, type and group are refreshed).
MERGE [content].[PlatformSettings] AS t
USING (VALUES
    -- Key                     Value                                                                                                   Type         Group      Label                          Description                                                                                         Public Sort
    ('store.announcements',   N'Free shipping on orders above ₹2,000
Cash on delivery available
7-day easy returns
Now open for sellers: list your products on VIENTo
Shop 10+ categories from trusted sellers',                                                                                          'multiline', 'store',   N'Announcement bar',           N'Messages scrolling in the bar at the top of every page. One message per line; leave empty to hide the bar.', 1, 10),
    ('store.demoNotice',      N'Test environment: payments are simulated',                                                           'text',      'store',   N'Test-environment notice',    N'Shown first in the announcement bar with a "Client demo" label. Leave empty in production.',       1, 20),
    ('store.footerAbout',     N'A growing marketplace for home, kitchen, fashion, tools and more, from VIENTo and trusted sellers across India.', 'text', 'store', N'Footer description', N'Short text under the logo in the site footer.',                                                       1, 30),
    ('store.footerNote',      N'Client demonstration website. No real transactions are processed.',                                  'text',      'store',   N'Footer note',                N'Text after the copyright line at the bottom of every page.',                                       1, 40),
    ('support.email',         N'support@vientodemo.com',                                                                             'email',     'support', N'Support email',              N'Shown on the contact page, the home page and the footer.',                                         1, 10),
    ('support.phone',         N'+91 90000 00000 (demo)',                                                                             'phone',     'support', N'Support phone',              N'Shown on the contact page, the home page and the footer.',                                         1, 20),
    ('support.hours',         N'Mon–Sat, 10 AM – 7 PM IST',                                                                          'text',      'support', N'Support hours',              N'When the support team answers calls and messages.',                                                 1, 30),
    ('company.address',       N'VIENTo Packaging Solutions, Industrial Area Phase II, India',                                        'text',      'company', N'Company address',            N'Registered or office address shown in the footer and on the contact page.',                        1, 10),
    ('company.legalName',     N'VIENTo',                                                                                             'text',      'company', N'Company name',               N'Name used in the copyright line.',                                                                  1, 20),
    ('whatsapp.chatEnabled',  N'false',                                                                                              'bool',      'whatsapp', N'WhatsApp "Chat with us" button', N'Shows a WhatsApp chat button on product and contact pages (needs the number below).',          1, 10),
    ('whatsapp.number',       N'',                                                                                                   'phone',     'whatsapp', N'WhatsApp number',           N'Number with country code, digits only, e.g. 919000000000.',                                         1, 20),
    ('social.instagram',      N'',                                                                                                   'url',       'social',  N'Instagram',                  N'Full https:// link. Leave empty to hide the icon.',                                                1, 10),
    ('social.facebook',       N'',                                                                                                   'url',       'social',  N'Facebook',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 20),
    ('social.youtube',        N'',                                                                                                   'url',       'social',  N'YouTube',                    N'Full https:// link. Leave empty to hide the icon.',                                                1, 30),
    ('social.x',              N'',                                                                                                   'url',       'social',  N'X (Twitter)',                N'Full https:// link. Leave empty to hide the icon.',                                                1, 40),
    ('social.linkedin',       N'',                                                                                                   'url',       'social',  N'LinkedIn',                   N'Full https:// link. Leave empty to hide the icon.',                                                1, 50),
    ('otp.whatsappEnabled',   N'false',                                                                                              'bool',      'login',   N'Send login / sign-up OTP on WhatsApp', N'On: OTP codes go to the user''s WhatsApp (Meta Cloud API). Off: OTP goes by SMS. Switch off once the SMS DLT template is approved.', 0, 10),
    ('ops.alertEmail',        N'ops@vientodemo.com',                                                                                 'email',     'operations', N'Operations alert email',  N'Internal address for operational alerts. Not shown on the storefront.',                            0, 10)
) AS s ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
ON t.[Key] = s.[Key]
WHEN MATCHED THEN UPDATE SET
    [ValueType] = s.[ValueType], [GroupName] = s.[GroupName], [Label] = s.[Label], [Description] = s.[Description],
    [IsPublic] = s.[IsPublic], [SortOrder] = s.[SortOrder]
WHEN NOT MATCHED THEN INSERT ([Key], [Value], [ValueType], [GroupName], [Label], [Description], [IsPublic], [SortOrder])
    VALUES (s.[Key], s.[Value], s.[ValueType], s.[GroupName], s.[Label], s.[Description], s.[IsPublic], s.[SortOrder]);
GO
