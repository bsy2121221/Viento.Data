-- Seed: category tree, attributes and values, category-attribute mapping, and the VIENTo brand. Safe to re-run:
-- rows are matched on their slug / code and only inserted when missing, so admin edits are never overwritten.
-- The 12 top-level categories match the storefront demo; products are listed in the sub-categories.

-- ---- Top-level categories ----
INSERT INTO [catalog].[Categories] ([ParentId], [Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [Depth], [SortOrder], [IsActive], [CommissionPercent], [DefaultHsnCode], [DefaultGstRate])
SELECT NULL, s.[Name], s.[Slug], s.[Description], s.[IconKey], s.[ImageUrl], s.[Colour], 0, s.[SortOrder], 1, s.[Commission], NULL, s.[Gst]
FROM (VALUES
    (N'Home Decoration',         'home-decor-gifts',      N'Hand-beaded cushion covers, placemats and table runners that bring warmth and festive sparkle to every room.', 'sparkles',     N'/images/products/decor-runner-gold-circles.jpeg', '#db2777', 1,  12.00, 5.00),
    (N'Power Tools',             'power-tools',           N'Sealing machines, air blowers, genuine spare parts and accessories for homes, shops and workshops.',          'wrench',       N'/images/products/sealer-blue-studio.jpeg',        '#ea580c', 2,  8.00,  18.00),
    (N'Home & Kitchen',          'home-kitchen',          N'Handcrafted dinnerware and everyday kitchen essentials for modern Indian homes.',                             'cooking-pot',  N'/images/products/kitchen-thali-set.jpeg',         '#ca8a04', 3,  10.00, 18.00),
    (N'Women Ethnic',            'women-ethnic',          N'Sarees, kurtis, suits and dupattas from trusted sellers across India.',                                       'shirt',        NULL, '#e11d48', 4,  15.00, 5.00),
    (N'Women Western',           'women-western',         N'Tops, dresses, jeans and co-ord sets for everyday style.',                                                    'shopping-bag', NULL, '#9333ea', 5,  15.00, 5.00),
    (N'Men',                     'men',                   N'Shirts, t-shirts, kurtas and everyday essentials for men.',                                                   'shirt',        NULL, '#2563eb', 6,  15.00, 5.00),
    (N'Kids & Toys',             'kids-toys',             N'Clothing, toys and baby care for little ones.',                                                               'baby',         NULL, '#0891b2', 7,  12.00, 5.00),
    (N'Beauty & Health',         'beauty-health',         N'Skincare, makeup, haircare and wellness products.',                                                           'heart-pulse',  NULL, '#c026d3', 8,  12.00, 18.00),
    (N'Jewellery & Accessories', 'jewellery-accessories', N'Fashion jewellery, watches, bags and accessories.',                                                           'gem',          NULL, '#d97706', 9,  15.00, 3.00),
    (N'Bags & Footwear',         'footwear',              N'Sandals, sneakers, handbags and travel bags.',                                                                'footprints',   NULL, '#16a34a', 10, 12.00, 5.00),
    (N'Electronics',             'electronics',           N'Mobile accessories, audio, smart gadgets and appliances.',                                                    'smartphone',   NULL, '#4f46e5', 11, 6.00,  18.00),
    (N'Sports & Fitness',        'sports-fitness',        N'Gym gear, yoga mats, sportswear and outdoor equipment.',                                                      'dumbbell',     NULL, '#059669', 12, 10.00, 18.00)
) AS s ([Name], [Slug], [Description], [IconKey], [ImageUrl], [Colour], [SortOrder], [Commission], [Gst])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = s.[Slug]);
GO

-- ---- Sub-categories (level 2) ----
INSERT INTO [catalog].[Categories] ([ParentId], [Name], [Slug], [Description], [IconKey], [Colour], [Depth], [SortOrder], [IsActive])
SELECT p.[Id], s.[Name], s.[Slug], s.[Description], p.[IconKey], p.[Colour], 1, s.[SortOrder], 1
FROM (VALUES
    ('home-decor-gifts',      N'Cushion Covers',             'cushion-covers',      N'Hand-beaded and embroidered cushion covers.', 1),
    ('home-decor-gifts',      N'Placemats & Table Runners',  'table-linen',         N'Beaded placemats, table runners and table sets.', 2),
    ('home-decor-gifts',      N'Festive Decor & Gifts',      'festive-decor',       N'Decorations and gift sets for every festival.', 3),
    ('power-tools',           N'Sealing Machines',           'sealing-machines',    N'Hand, impulse and continuous band sealers.', 1),
    ('power-tools',           N'Spare Parts & Accessories',  'tool-spares',         N'Heating elements, Teflon tape and accessory kits.', 2),
    ('power-tools',           N'Air Blowers',                'air-blowers',         N'Electric air blowers for cleaning and drying.', 3),
    ('home-kitchen',          N'Dinnerware',                 'dinnerware',          N'Thali sets, plates and bowls.', 1),
    ('home-kitchen',          N'Kitchen Tools & Storage',    'kitchen-tools',       N'Everyday kitchen tools and storage.', 2),
    ('women-ethnic',          N'Sarees',                     'sarees',              N'Silk, cotton and printed sarees.', 1),
    ('women-ethnic',          N'Kurtis & Suits',             'kurtis-suits',        N'Kurtis, kurta sets and salwar suits.', 2),
    ('women-ethnic',          N'Dupattas',                   'dupattas',            N'Bandhej, printed and embroidered dupattas.', 3),
    ('women-western',         N'Tops & Dresses',             'tops-dresses',        N'Tops, tunics and dresses.', 1),
    ('women-western',         N'Jeans & Trousers',           'jeans-trousers',      N'Jeans, trousers and palazzos.', 2),
    ('men',                   N'Shirts',                     'men-shirts',          N'Casual and formal shirts.', 1),
    ('men',                   N'T-Shirts',                   'men-tshirts',         N'Round neck, polo and printed t-shirts.', 2),
    ('men',                   N'Kurtas & Ethnic Wear',       'men-ethnic',          N'Kurtas, kurta sets and Nehru jackets.', 3),
    ('kids-toys',             N'Kids Clothing',              'kids-clothing',       N'Clothing for babies and kids.', 1),
    ('kids-toys',             N'Toys & Games',               'toys-games',          N'Wooden toys, puzzles and games.', 2),
    ('beauty-health',         N'Skincare',                   'skincare',            N'Face, body and sun care.', 1),
    ('beauty-health',         N'Makeup',                     'makeup',              N'Lips, eyes and face makeup.', 2),
    ('beauty-health',         N'Haircare',                   'haircare',            N'Hair oils, shampoos and styling.', 3),
    ('jewellery-accessories', N'Fashion Jewellery',          'fashion-jewellery',   N'Earrings, necklaces, bangles and sets.', 1),
    ('jewellery-accessories', N'Watches',                    'watches',             N'Analog and digital watches.', 2),
    ('footwear',              N'Women Footwear',             'women-footwear',      N'Sandals, flats and heels.', 1),
    ('footwear',              N'Men Footwear',               'men-footwear',        N'Sneakers, sandals and formal shoes.', 2),
    ('footwear',              N'Handbags & Travel Bags',     'bags',                N'Handbags, backpacks and travel bags.', 3),
    ('electronics',           N'Mobile Accessories',         'mobile-accessories',  N'Chargers, cables, cases and power banks.', 1),
    ('electronics',           N'Audio',                      'audio',               N'Earphones, headphones and speakers.', 2),
    ('sports-fitness',        N'Gym & Fitness Equipment',    'fitness-equipment',   N'Dumbbells, bands and home gym gear.', 1),
    ('sports-fitness',        N'Yoga',                       'yoga',                N'Yoga mats, blocks and straps.', 2),
    ('sports-fitness',        N'Sportswear',                 'sportswear',          N'Track pants, t-shirts and shorts for sport.', 3)
) AS s ([ParentSlug], [Name], [Slug], [Description], [SortOrder])
JOIN [catalog].[Categories] p ON p.[Slug] = s.[ParentSlug]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Categories] c WHERE c.[Slug] = s.[Slug]);
GO

-- ---- Attributes ----
INSERT INTO [catalog].[Attributes] ([Code], [Name], [InputType], [IsVariantAxis], [IsFilterable], [SortOrder], [IsActive])
SELECT s.[Code], s.[Name], s.[InputType], s.[IsVariantAxis], 1, s.[SortOrder], 1
FROM (VALUES
    ('colour',    N'Colour',    2, 1, 1),
    ('size',      N'Size',      1, 1, 2),
    ('shoe-size', N'Shoe size', 1, 1, 3),
    ('material',  N'Material',  1, 0, 4),
    ('occasion',  N'Occasion',  1, 0, 5)
) AS s ([Code], [Name], [InputType], [IsVariantAxis], [SortOrder])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Attributes] a WHERE a.[Code] = s.[Code]);
GO

INSERT INTO [catalog].[AttributeValues] ([AttributeId], [Value], [Slug], [ColourHex], [SortOrder], [IsActive])
SELECT a.[Id], s.[Value], s.[Slug], s.[Hex], s.[SortOrder], 1
FROM (VALUES
    ('colour', N'Black', 'black', '#111827', 1),       ('colour', N'White', 'white', '#ffffff', 2),
    ('colour', N'Grey', 'grey', '#9ca3af', 3),         ('colour', N'Red', 'red', '#dc2626', 4),
    ('colour', N'Maroon', 'maroon', '#7f1d1d', 5),     ('colour', N'Pink', 'pink', '#ec4899', 6),
    ('colour', N'Coral', 'coral', '#f97362', 7),       ('colour', N'Orange', 'orange', '#f97316', 8),
    ('colour', N'Yellow', 'yellow', '#facc15', 9),     ('colour', N'Gold', 'gold', '#d4a017', 10),
    ('colour', N'Beige', 'beige', '#e7d8b8', 11),      ('colour', N'Ivory', 'ivory', '#fffaf0', 12),
    ('colour', N'Brown', 'brown', '#92400e', 13),      ('colour', N'Green', 'green', '#16a34a', 14),
    ('colour', N'Emerald', 'emerald', '#047857', 15),  ('colour', N'Blue', 'blue', '#2563eb', 16),
    ('colour', N'Royal Blue', 'royal-blue', '#1d4ed8', 17), ('colour', N'Navy', 'navy', '#1e3a8a', 18),
    ('colour', N'Purple', 'purple', '#7c3aed', 19),    ('colour', N'Silver', 'silver', '#c0c0c0', 20),
    ('colour', N'Multicolour', 'multicolour', '#a855f7', 21),
    ('size', N'XS', 'xs', NULL, 1), ('size', N'S', 's', NULL, 2), ('size', N'M', 'm', NULL, 3), ('size', N'L', 'l', NULL, 4),
    ('size', N'XL', 'xl', NULL, 5), ('size', N'XXL', 'xxl', NULL, 6), ('size', N'3XL', '3xl', NULL, 7),
    ('size', N'Free Size', 'free-size', NULL, 8),
    ('shoe-size', N'UK 3', 'uk-3', NULL, 1), ('shoe-size', N'UK 4', 'uk-4', NULL, 2), ('shoe-size', N'UK 5', 'uk-5', NULL, 3),
    ('shoe-size', N'UK 6', 'uk-6', NULL, 4), ('shoe-size', N'UK 7', 'uk-7', NULL, 5), ('shoe-size', N'UK 8', 'uk-8', NULL, 6),
    ('shoe-size', N'UK 9', 'uk-9', NULL, 7), ('shoe-size', N'UK 10', 'uk-10', NULL, 8), ('shoe-size', N'UK 11', 'uk-11', NULL, 9),
    ('material', N'Cotton', 'cotton', NULL, 1), ('material', N'Silk', 'silk', NULL, 2), ('material', N'Rayon', 'rayon', NULL, 3),
    ('material', N'Polyester', 'polyester', NULL, 4), ('material', N'Linen', 'linen', NULL, 5), ('material', N'Georgette', 'georgette', NULL, 6),
    ('material', N'Velvet', 'velvet', NULL, 7), ('material', N'Glass Beads', 'glass-beads', NULL, 8), ('material', N'Leather', 'leather', NULL, 9),
    ('material', N'Metal', 'metal', NULL, 10), ('material', N'Brass', 'brass', NULL, 11), ('material', N'Bronze Finish', 'bronze-finish', NULL, 12),
    ('material', N'Stainless Steel', 'stainless-steel', NULL, 13), ('material', N'Plastic', 'plastic', NULL, 14), ('material', N'Wood', 'wood', NULL, 15),
    ('occasion', N'Casual', 'casual', NULL, 1), ('occasion', N'Festive', 'festive', NULL, 2), ('occasion', N'Party', 'party', NULL, 3),
    ('occasion', N'Wedding', 'wedding', NULL, 4), ('occasion', N'Office', 'office', NULL, 5)
) AS s ([Code], [Value], [Slug], [Hex], [SortOrder])
JOIN [catalog].[Attributes] a ON a.[Code] = s.[Code]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[AttributeValues] v WHERE v.[AttributeId] = a.[Id] AND v.[Slug] = s.[Slug]);
GO

-- ---- Which attributes each top-level category uses (sub-categories inherit them) ----
INSERT INTO [catalog].[CategoryAttributes] ([CategoryId], [AttributeId], [IsRequired], [SortOrder])
SELECT c.[Id], a.[Id], s.[IsRequired], s.[SortOrder]
FROM (VALUES
    ('home-decor-gifts', 'colour', 0, 1), ('home-decor-gifts', 'material', 0, 2), ('home-decor-gifts', 'occasion', 0, 3),
    ('power-tools', 'colour', 0, 1),
    ('home-kitchen', 'colour', 0, 1), ('home-kitchen', 'material', 0, 2),
    ('women-ethnic', 'colour', 0, 1), ('women-ethnic', 'size', 0, 2), ('women-ethnic', 'material', 1, 3), ('women-ethnic', 'occasion', 0, 4),
    ('women-western', 'colour', 0, 1), ('women-western', 'size', 1, 2), ('women-western', 'material', 0, 3), ('women-western', 'occasion', 0, 4),
    ('men', 'colour', 0, 1), ('men', 'size', 1, 2), ('men', 'material', 0, 3), ('men', 'occasion', 0, 4),
    ('kids-toys', 'colour', 0, 1), ('kids-toys', 'size', 0, 2), ('kids-toys', 'material', 0, 3),
    ('beauty-health', 'colour', 0, 1),
    ('jewellery-accessories', 'colour', 0, 1), ('jewellery-accessories', 'material', 0, 2), ('jewellery-accessories', 'occasion', 0, 3),
    ('footwear', 'colour', 0, 1), ('footwear', 'shoe-size', 0, 2), ('footwear', 'material', 0, 3),
    ('electronics', 'colour', 0, 1),
    ('sports-fitness', 'colour', 0, 1), ('sports-fitness', 'size', 0, 2), ('sports-fitness', 'material', 0, 3)
) AS s ([CategorySlug], [Code], [IsRequired], [SortOrder])
JOIN [catalog].[Categories] c ON c.[Slug] = s.[CategorySlug]
JOIN [catalog].[Attributes] a ON a.[Code] = s.[Code]
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[CategoryAttributes] x WHERE x.[CategoryId] = c.[Id] AND x.[AttributeId] = a.[Id]);
GO

-- ---- Brands ----
INSERT INTO [catalog].[Brands] ([Name], [Slug], [IsActive])
SELECT s.[Name], s.[Slug], 1
FROM (VALUES (N'VIENTo', 'viento')) AS s ([Name], [Slug])
WHERE NOT EXISTS (SELECT 1 FROM [catalog].[Brands] b WHERE b.[Slug] = s.[Slug]);
GO
