-- Seed (Phase 6): the home page as it was hard-coded before Phase 6 (same order, text, links and pictures), now
-- managed by admins at /admin/home. Runs only while the home page has no sections and no home banners yet, so the
-- admin's changes are never overwritten. Pictures under /images/... are files of the storefront site.
IF NOT EXISTS (SELECT 1 FROM [content].[Banners] WHERE [Placement] LIKE 'home.%')
BEGIN
    INSERT INTO [content].[Banners]
        ([Placement], [Name], [Eyebrow], [Title], [AltTitle], [Subtitle], [ImageUrl], [ImageAlt], [LinkUrl], [CtaText],
         [SecondaryLinkUrl], [SecondaryCtaText], [Theme], [AccentColour], [PriceSource], [SortOrder])
    VALUES
        ('home.hero', N'Festive sale', N'FESTIVE SALE', N'UP TO|{maxDiscount}% OFF', N'FESTIVE|OFFERS',
         N'On **Home Decoration**, **Power Tools** and **Home & Kitchen**. Celebrate with handcrafted pieces and tools that last.',
         NULL, NULL, N'/products', N'Shop now', NULL, NULL, 'dark', NULL, NULL, 10),
        ('home.promo', N'Home Decoration promo', N'Home Decoration', N'Handcrafted for every room', NULL,
         N'Hand-beaded cushions, placemats & table runners.',
         N'/images/products/decor-placemat-fern-ivory.jpeg', NULL, N'/collections/home-decor-gifts', N'Shop Décor', NULL, NULL,
         'photo', NULL, 'category:home-decor-gifts', 10),
        ('home.promo', N'Home & Kitchen promo', N'Home & Kitchen', N'Festive dining, golden thali sets', NULL,
         N'Mirror-polished dinnerware with engraved detail.',
         N'/images/banner/thali.webp', NULL, N'/collections/home-kitchen', N'Shop Kitchen', NULL, NULL,
         'cutout', NULL, 'category:home-kitchen', 20),
        ('home.feature', N'Air blower feature', N'New in Power Tools', N'Blow strong.|Clean fast.', NULL,
         N'VIENTo Electric Air Blower 700W. One blower, multiple uses.',
         N'/images/banner/blower.webp', N'VIENTo Electric Air Blower 700W', N'/collections/power-tools', N'Buy now',
         N'/collections/power-tools', N'Shop all Power Tools', 'dark', '#dc2626', 'product:viento-electric-air-blower-700w', 10);
    PRINT N'Seeded the home page banners';
END
GO

IF NOT EXISTS (SELECT 1 FROM [content].[HomeSections] WHERE [Page] = 'home')
BEGIN
    DECLARE @Id INT;

    -- 1 Hero
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Placement], [SourceRule], [SortOrder])
    VALUES ('hero', N'Hero banner', 'home.hero', N'{"showMaxDiscount":true}', 10);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [ImageUrl], [ImageAlt], [LinkUrl], [SortOrder])
    VALUES (@Id, 'scene', N'Home Decoration', N'/images/banner/cushion.webp', N'Hand-beaded coral cushion cover', N'/collections/home-decor-gifts', 1),
           (@Id, 'scene', N'Home & Kitchen', N'/images/banner/thali.webp', N'Golden bronze thali dinner set', N'/collections/home-kitchen', 2),
           (@Id, 'scene', N'Power Tools', N'/images/banner/blower.webp', N'VIENTo red electric air blower', N'/collections/power-tools', 3);

    -- 2 Category strip
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [SortOrder])
    VALUES ('category_strip', N'Category strip', N'Shop from {categoryCount}+ categories', 20);

    -- 3 Category tiles
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('category_tiles', N'Featured collections', N'Featured collections', N'Find what you need', N'/products', N'View all products', 30);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [CtaText], [LinkUrl], [ImageUrl], [Variant], [SortOrder])
    VALUES (@Id, 'tile', N'Home Decoration', N'Shop Décor', N'/collections/home-decor-gifts', N'/images/products/decor-cushion-coral.jpeg', 'cover', 1),
           (@Id, 'tile', N'Power Tools', N'Shop Tools', N'/collections/power-tools', N'/images/banner/blower.webp', 'contain', 2),
           (@Id, 'tile', N'Home & Kitchen', N'Shop Kitchen', N'/collections/home-kitchen', N'/images/products/kitchen-thali-serving.jpeg', 'cover', 3),
           (@Id, 'tile', N'Shop All', N'Explore Everything', N'/products', N'/images/products/decor-placemat-serpent.jpeg', 'cover', 4);

    -- 4 Trending products
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [LinkUrl], [LinkText], [SourceRule], [SortOrder])
    VALUES ('product_row', N'Trending products', N'See it in action', N'Trending right now', N'/products', N'See all collection',
            N'{"featured":true,"sort":"newest","limit":6}', 40);

    -- 5 Promotional banner pair
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Placement], [SortOrder])
    VALUES ('banner_pair', N'Promotional banners', 'home.promo', 50);

    -- 6 Best sellers by category
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [Subtitle], [SourceRule], [SortOrder])
    VALUES ('product_tabs', N'Best sellers tabs', N'Loved by homes & businesses across India', N'Popular picks from every category on VIENTo.',
            N'{"limit":6}', 60);

    -- 7 Power tools feature banner
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Subtitle], [Placement], [SortOrder])
    VALUES ('feature_banner', N'Air blower feature', N'Ideal for', 'home.feature', 70);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'spec', 'zap', N'700 W', N'Power', 1),
           (@Id, 'spec', 'fan', N'16,000', N'RPM', 2),
           (@Id, 'spec', 'wind', N'2.8 m³', N'Air flow / min', 3),
           (@Id, 'spec', 'feather', N'1.3 kg', N'Lightweight', 4),
           (@Id, 'chip', 'house', N'Home', NULL, 5),
           (@Id, 'chip', 'car', N'Car', NULL, 6),
           (@Id, 'chip', 'wrench', N'Workshop', NULL, 7),
           (@Id, 'chip', 'laptop', N'Electronics', NULL, 8),
           (@Id, 'chip', 'leaf', N'Garden', NULL, 9);

    -- 8 Endless product feed
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Title], [Subtitle], [SourceRule], [SortOrder])
    VALUES ('product_feed', N'Products for you', N'Products for you', N'Everything on VIENTo. Keep scrolling to see more.',
            N'{"sort":"newest","pageSize":24}', 80);

    -- 9 Sell on VIENTo
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('seller_cta', N'Sell on VIENTo', N'For sellers', N'Sell your products on VIENTo',
            N'Manufacturers, wholesalers, artisans and home businesses: list your products and grow with us. {sellerCount}',
            N'/sell', N'Start selling', 90);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'perk', 'users', N'Reach new customers', N'Get discovered by shoppers across India.', 1),
           (@Id, 'perk', 'badge-percent', N'Low commission', N'Simple, transparent per-order commission.', 2),
           (@Id, 'perk', 'package-check', N'Easy listing', N'Our team helps you list your catalogue.', 3),
           (@Id, 'perk', 'indian-rupee', N'Regular payouts', N'Earnings settled straight to your bank.', 4);

    -- 10 Testimonials: added switched off (IsActive = 0). Replace the items with real customer reviews, then switch it on in Admin > Home page.
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [SourceRule], [SortOrder], [IsActive])
    VALUES ('testimonials', N'Testimonials', N'What customers say', N'Stories from our customers', NULL, NULL, 100, 0);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [Title], [Subtitle], [Body], [SortOrder])
    VALUES (@Id, 'testimonial', N'Meera K.', N'Home bakery, Pune', N'Our cookie pouches finally look shop-ready. The seal is neat and the machine heats up in seconds.', 1),
           (@Id, 'testimonial', N'Imran S.', N'Dry fruit wholesaler, Hyderabad', N'We pack close to 400 bags a day. The heavy duty sealer handles thick laminated film without any wrinkles.', 2),
           (@Id, 'testimonial', N'Lakshmi R.', N'Spice exporter, Kochi', N'The spare elements in the box and the simple replacement guide meant zero downtime in our first year.', 3);

    -- 11 The VIENTo promise
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [SortOrder])
    VALUES ('promise', N'The VIENTo promise', N'The VIENTo promise', N'Made to last. Priced to make sense.',
            N'The same promise on every product, whichever range you shop.', 110);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [SortOrder])
    VALUES (@Id, 'perk', 'gem', N'Premium Quality', N'Every product is quality-checked before it leaves our warehouse.', 1),
           (@Id, 'perk', 'hand-heart', N'Handcrafted by Artisans', N'Our décor and dinnerware are finished by skilled Indian craftspeople.', 2),
           (@Id, 'perk', 'wrench', N'Genuine Spare Parts', N'Elements, Teflon cloth and accessories made for VIENTo machines.', 3),
           (@Id, 'perk', 'headphones', N'Real Human Support', N'Help choosing, setting up and caring for every purchase.', 4);

    -- 12 Customer support
    INSERT INTO [content].[HomeSections] ([Type], [Name], [Eyebrow], [Title], [Subtitle], [LinkUrl], [LinkText], [SortOrder])
    VALUES ('support', N'Customer support', N'We are here to help', N'Customer support',
            N'Questions about a product, a bulk order or tracking a delivery? Reach us whichever way suits you.', N'/contact', N'Contact us', 120);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [Body], [SortOrder])
    VALUES (@Id, 'contact', 'mail', N'Email Support', N'We reply within 24 hours.', N'{{support.email}}', 1),
           (@Id, 'contact', 'phone', N'Call Us', N'Speak directly with our team.', N'{{support.phone}}', 2),
           (@Id, 'contact', 'clock', N'Support Hours', N'Monday to Saturday.', N'10:00 AM – 7:00 PM IST', 3);

    -- 13 Trust icons
    INSERT INTO [content].[HomeSections] ([Type], [Name], [SortOrder])
    VALUES ('trust_bar', N'Trust icons', 130);
    SET @Id = SCOPE_IDENTITY();
    INSERT INTO [content].[HomeSectionItems] ([SectionId], [ItemType], [IconKey], [Title], [Subtitle], [Colour], [SortOrder])
    VALUES (@Id, 'trust', 'badge-check', N'Verified Sellers', N'Every seller is reviewed', '#db2777', 1),
           (@Id, 'trust', 'truck', N'Free Shipping', N'On orders above ₹2,000', '#9333ea', 2),
           (@Id, 'trust', 'banknote', N'Cash on Delivery', N'Pay when it arrives', '#2563eb', 3),
           (@Id, 'trust', 'rotate-ccw', N'7-Day Returns', N'Easy return & exchange', '#0891b2', 4),
           (@Id, 'trust', 'shield-check', N'1-Year Warranty', N'On all VIENTo machines', '#16a34a', 5),
           (@Id, 'trust', 'lock', N'Secure Checkout', N'UPI, cards & net banking', '#ea580c', 6);

    PRINT N'Seeded the home page sections';
END
GO
