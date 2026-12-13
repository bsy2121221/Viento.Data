-- Removes the client-demo wording from an existing database (production go-live). Safe to run more than once:
-- only values still equal to the old demo defaults are changed, so anything an admin has already edited is kept.
SET NOCOUNT ON;

-- Settings: the "Client demo" notice, the demo footer note and the placeholder contact details.
DELETE FROM [content].[PlatformSettings] WHERE [Key] = 'store.demoNotice';
UPDATE [content].[PlatformSettings] SET [Value] = N'', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] = 'store.footerNote' AND [Value] = N'Client demonstration website. No real transactions are processed.';
UPDATE [content].[PlatformSettings] SET [Value] = N'admin@vientobazar.com', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] IN ('support.email', 'ops.alertEmail') AND [Value] LIKE N'%@vientodemo.com';
UPDATE [content].[PlatformSettings] SET [Value] = N'', [UpdatedAt] = SYSUTCDATETIME()
WHERE [Key] = 'support.phone' AND [Value] = N'+91 90000 00000 (demo)';

-- CMS pages: the "Sample ... prepared for the demo" banner and the demo / test-environment paragraphs of the Terms.
UPDATE [content].[CmsPages]
SET [Body] = REPLACE(REPLACE([Body],
        N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10), N''),
        N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10), N''),
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Body] LIKE N'%prepared for the demo%';
UPDATE [content].[CmsPages]
SET [Body] = REPLACE(REPLACE([Body],
        N'> Sample company text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(10) + CHAR(10), N''),
        N'> Sample policy text prepared for the demo. Final wording will be supplied by VIENTo.' + CHAR(10) + CHAR(10), N''),
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Body] LIKE N'%prepared for the demo%';

UPDATE [content].[CmsPages]
SET [Body] = N'## Orders
An order is confirmed once you receive the order confirmation by SMS or email. A seller may cancel an order if an item is unavailable; any amount you paid is then refunded to the original payment method.

## Product information
Product descriptions, images and specifications are provided by VIENTo and its sellers. If an item you receive does not match its description, you can request a return under our Returns policy.',
    [UpdatedAt] = SYSUTCDATETIME()
WHERE [Slug] = 'terms' AND [Body] LIKE N'%client demonstration%';

-- Home page: the sample testimonials are switched off (replace them with real reviews, then switch the block on).
UPDATE [content].[HomeSections]
SET [IsActive] = 0, [SourceRule] = NULL, [Subtitle] = NULL, [UpdatedAt] = SYSUTCDATETIME()
WHERE [Type] = 'testimonials' AND [SourceRule] LIKE N'%"demo"%';

-- Official store contact email.
UPDATE [people].[Persons] SET [Email] = N'admin@vientobazar.com' WHERE [Email] = N'store@vientodemo.com';
UPDATE [sellers].[Sellers] SET [SupportEmail] = N'admin@vientobazar.com' WHERE [SupportEmail] = N'store@vientodemo.com';
GO
