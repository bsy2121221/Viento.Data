-- Seed: the original VIENTo products, listed by the VIENTo Official Store (generated from the demo UI's seed data).
-- Run after sellers.OfficialStore.sql. Each product is inserted only when its slug does not exist yet, so edits made
-- later in the seller panel are never overwritten. Images point at the web app's /images/products folder.

-- VIENTo Poly Sealing Machine 12" (Orange)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-poly-sealing-machine-12-orange')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPX762V7FF', @SellerId, @CategoryId, @BrandId, N'VIENTo Poly Sealing Machine 12" (Orange)', 'viento-poly-sealing-machine-12-orange',
         N'Countertop hand sealer with 8-level temperature control and a 12-inch seal.',
         N'The VIENTo Poly Sealing Machine is built for everyday packing in retail counters, sweet shops, bakeries and home businesses. Its electronic circuit control heats instantly, so there is no warm-up time, and the timer knob lets you match heat to film thickness for a clean, airtight seal every time. The powder-coated metal body sits firmly on the bench while the lever arm closes with a light press.',
         '8422', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS12-OR', 1999.00, 1499.00, 2400, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'orange';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'orange') WHERE [Id] = @VariantId;

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 42, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 42, 42, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-features.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 2, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-why.jpeg', N'VIENTo Poly Sealing Machine 12" (Orange)', 3, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'300 mm (12")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'300 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.15 mm', 4),
        (@ProductId, N'Body', N'Powder-coated metal', 5),
        (@ProductId, N'Weight', N'2.4 kg', 6),
        (@ProductId, N'Warranty', N'1 year', 7);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'No warm-up needed: seals in 2–3 seconds', 0),
        (@ProductId, N'8-level temperature adjustment for different films', 1),
        (@ProductId, N'Electronic circuit control with timer knob', 2),
        (@ProductId, N'Includes 2 free heating elements and Teflon cloth', 3),
        (@ProductId, N'1-year manufacturer guarantee', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-poly-sealing-machine-12-orange';
END
GO

-- VIENTo Poly Sealing Machine 12" (Royal Blue)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-poly-sealing-machine-12-royal-blue')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPUGQWMJLG', @SellerId, @CategoryId, @BrandId, N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 'viento-poly-sealing-machine-12-royal-blue',
         N'The same trusted 12-inch hand sealer in a royal blue finish.',
         N'Our best-selling 12-inch hand sealer in a royal blue finish. It seals polythene, PP and laminated pouches for snacks, spices, dry fruits, stationery and hardware. Electronic heat control and an audible cycle indicator make it easy for new staff to get a smooth, consistent seal from the first day.',
         '8422', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS12-BL', 1999.00, 1499.00, 2400, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'royal-blue';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'royal-blue') WHERE [Id] = @VariantId;

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 35, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 35, 35, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-studio.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-features.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 2, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Poly Sealing Machine 12" (Royal Blue)', 3, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'300 mm (12")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'300 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.15 mm', 4),
        (@ProductId, N'Body', N'Powder-coated metal', 5),
        (@ProductId, N'Weight', N'2.4 kg', 6),
        (@ProductId, N'Warranty', N'1 year', 7);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Instant heating with electronic circuit control', 0),
        (@ProductId, N'Adjustable timer for thin and thick films', 1),
        (@ProductId, N'Light-press lever arm with comfort grip knob', 2),
        (@ProductId, N'Includes 2 free heating elements', 3),
        (@ProductId, N'1-year manufacturer guarantee', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-poly-sealing-machine-12-royal-blue';
END
GO

-- VIENTo Heavy Duty Impulse Sealer 16"
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-heavy-duty-impulse-sealer-16')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPXHZZML2R', @SellerId, @CategoryId, @BrandId, N'VIENTo Heavy Duty Impulse Sealer 16"', 'viento-heavy-duty-impulse-sealer-16',
         N'Longer 16-inch seal and wider 5 mm seam for thick and laminated bags.',
         N'Designed for grocery wholesalers, rice and pulse packers and hardware suppliers, the Heavy Duty Impulse Sealer delivers a 5 mm wide seam across 16 inches. The reinforced arm and higher-wattage element handle thicker laminated films without wrinkling, and the impulse design only draws power during the sealing cycle.',
         '8422', 18, 3, 7, 1, 1, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-IS16-HD', 3499.00, 2899.00, 4100, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 8, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 8, 8, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-why.jpeg', N'VIENTo Heavy Duty Impulse Sealer 16"', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Heavy Duty Impulse Sealer 16"', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'400 mm (16")', 0),
        (@ProductId, N'Seal width', N'5 mm', 1),
        (@ProductId, N'Power', N'600 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Film thickness', N'Up to 0.30 mm', 4),
        (@ProductId, N'Weight', N'4.1 kg', 5),
        (@ProductId, N'Warranty', N'1 year', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'16-inch seal length with 5 mm wide seam', 0),
        (@ProductId, N'Handles laminated and thick LDPE bags', 1),
        (@ProductId, N'Reinforced arm for continuous shift use', 2),
        (@ProductId, N'Power draw only during the sealing cycle', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-heavy-duty-impulse-sealer-16';
END
GO

-- VIENTo Continuous Band Sealer FR-900
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-continuous-band-sealer-fr900')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP6JBCYAR8', @SellerId, @CategoryId, @BrandId, N'VIENTo Continuous Band Sealer FR-900', 'viento-continuous-band-sealer-fr900',
         N'Conveyor band sealer with digital temperature control and batch coding.',
         N'The FR-900 continuous band sealer moves pouches along a conveyor while sealing, making it ideal for food processing units, pharma packers and FMCG distributors. Digital temperature control, adjustable conveyor speed and an embossed date coder keep output consistent at production volumes.',
         '8422', 18, 3, 7, 1, 1, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-BS900', 16900.00, 14500.00, 28000, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 4, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 4, 4, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-features.jpeg', N'VIENTo Continuous Band Sealer FR-900', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Continuous Band Sealer FR-900', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Sealing speed', N'0–12 m/min', 0),
        (@ProductId, N'Seal width', N'10 mm', 1),
        (@ProductId, N'Temperature range', N'0–300 °C', 2),
        (@ProductId, N'Power', N'770 W', 3),
        (@ProductId, N'Max load on conveyor', N'3 kg', 4),
        (@ProductId, N'Weight', N'28 kg', 5),
        (@ProductId, N'Warranty', N'1 year', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Continuous conveyor sealing up to 12 m/min', 0),
        (@ProductId, N'Digital temperature controller', 1),
        (@ProductId, N'Embossed batch and date coding', 2),
        (@ProductId, N'Horizontal and vertical operation', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-continuous-band-sealer-fr900';
END
GO

-- VIENTo Portable Sealing Machine 8"
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-portable-sealing-machine-8')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'sealing-machines');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPR9R2CR4F', @SellerId, @CategoryId, @BrandId, N'VIENTo Portable Sealing Machine 8"', 'viento-portable-sealing-machine-8',
         N'Compact 8-inch sealer for home kitchens, stalls and small batches.',
         N'A lighter 8-inch version of the VIENTo hand sealer for home kitchens, market stalls and exhibitions. It takes up very little counter space, packs easily into a carry bag and gives the same clean seal on snack, spice and grocery pouches.',
         '8422', 18, 3, 7, 1, 0, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HS08-PT', 1399.00, 1099.00, 1500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 0, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 0, 0, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Portable Sealing Machine 8"', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-studio.jpeg', N'VIENTo Portable Sealing Machine 8"', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Seal length', N'200 mm (8")', 0),
        (@ProductId, N'Seal width', N'2 mm', 1),
        (@ProductId, N'Power', N'200 W', 2),
        (@ProductId, N'Voltage', N'220–240 V AC, 50 Hz', 3),
        (@ProductId, N'Weight', N'1.5 kg', 4),
        (@ProductId, N'Warranty', N'1 year', 5);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Compact 8-inch seal length', 0),
        (@ProductId, N'Lightweight and easy to carry', 1),
        (@ProductId, N'Adjustable heat for thin films', 2),
        (@ProductId, N'Ideal for home and small businesses', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-portable-sealing-machine-8';
END
GO

-- VIENTo Packaging Machine Accessories Kit
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-sealing-machine-accessories-kit')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP7LTDPTEB', @SellerId, @CategoryId, @BrandId, N'VIENTo Packaging Machine Accessories Kit', 'viento-sealing-machine-accessories-kit',
         N'Teflon cloth strips, heating elements and a screwdriver for routine care.',
         N'Everything you need to keep a VIENTo hand sealer running smoothly: two Teflon cloth strips, two nichrome heating elements and a compact screwdriver. Replacing worn Teflon cloth keeps seals smooth and stops film from sticking to the bar.',
         '8422', 18, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-ACC-KIT12', 349.00, 349.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 120, 0, 20, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 120, 120, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Packaging Machine Accessories Kit', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Packaging Machine Accessories Kit', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Compatible with', N'VIENTo 12" hand sealers', 0),
        (@ProductId, N'Contents', N'2 Teflon strips, 2 elements, 1 screwdriver', 1),
        (@ProductId, N'Teflon strip size', N'320 × 20 mm', 2);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'2 × Teflon cloth strips', 0),
        (@ProductId, N'2 × nichrome heating elements', 1),
        (@ProductId, N'Compact screwdriver included', 2),
        (@ProductId, N'Fits VIENTo 12" hand sealers', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-sealing-machine-accessories-kit';
END
GO

-- VIENTo Replacement Heating Element 12" (Pack of 2)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-replacement-heating-element-12')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPLDJC3ZAM', @SellerId, @CategoryId, @BrandId, N'VIENTo Replacement Heating Element 12" (Pack of 2)', 'viento-replacement-heating-element-12',
         N'Genuine nichrome heating elements with a step-by-step replacement guide.',
         N'Genuine VIENTo nichrome heating elements made for even heat across the full seal length. Each pack contains two elements and comes with the four-step replacement guide: loosen the screws and remove the cover, replace the heat seal strip, reset the cover and cloth, then tighten the screws.',
         '8422', 18, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-SP-HE12', 199.00, 199.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 200, 0, 25, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 200, 200, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-blue-guide.jpeg', N'VIENTo Replacement Heating Element 12" (Pack of 2)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/sealer-blue-kit.jpeg', N'VIENTo Replacement Heating Element 12" (Pack of 2)', 1, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Length', N'300 mm (12")', 0),
        (@ProductId, N'Width', N'2 mm', 1),
        (@ProductId, N'Material', N'Nichrome', 2),
        (@ProductId, N'Pack size', N'2 elements', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Pack of 2 genuine elements', 0),
        (@ProductId, N'Even heat across the full 12" bar', 1),
        (@ProductId, N'Replace in under five minutes', 2),
        (@ProductId, N'Fits VIENTo 12" hand sealers', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-replacement-heating-element-12';
END
GO

-- VIENTo Teflon Cloth Tape Roll (10 m)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-teflon-cloth-tape-roll')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'tool-spares');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPKLKH3WP6', @SellerId, @CategoryId, @BrandId, N'VIENTo Teflon Cloth Tape Roll (10 m)', 'viento-teflon-cloth-tape-roll',
         N'Heat-resistant PTFE tape that stops film from sticking to the sealing bar.',
         N'A 10-metre roll of heat-resistant PTFE-coated glass cloth tape. Cut it to length for hand, impulse and band sealers. It protects the heating element and keeps the seal surface smooth.',
         '3919', 18, 3, 7, 1, 0, N'Representative image. Final photography for this model is pending.', @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-ACC-PTFE10', 249.00, 249.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 64, 0, 15, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 64, 64, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/sealer-orange-kit.jpeg', N'VIENTo Teflon Cloth Tape Roll (10 m)', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Length', N'10 m', 0),
        (@ProductId, N'Width', N'20 mm', 1),
        (@ProductId, N'Thickness', N'0.13 mm', 2),
        (@ProductId, N'Max temperature', N'260 °C', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'10 m roll, 20 mm wide', 0),
        (@ProductId, N'Heat resistant up to 260 °C', 1),
        (@ProductId, N'Self-adhesive backing', 2),
        (@ProductId, N'Cut to any sealer length', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-teflon-cloth-tape-roll';
END
GO

-- VIENTo Electric Air Blower 700W
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'viento-electric-air-blower-700w')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'air-blowers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPLSVRVZKT', @SellerId, @CategoryId, @BrandId, N'VIENTo Electric Air Blower 700W', 'viento-electric-air-blower-700w',
         N'Powerful 700 W, 16,000 RPM blower for home, car, workshop and electronics cleaning.',
         N'Blow strong, clean fast. The VIENTo Electric Air Blower pairs a high-speed 700 W motor with a lightweight 1.3 kg ABS body, so you can clear dust from keyboards and CPUs, car interiors, workshop benches and garden paths in seconds. Attach the nozzle, plug in and direct the airflow where you need it.',
         '8414', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-PT-BLOW700', 1999.00, 1299.00, 1300, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 45, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 45, 45, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/power-air-blower-main.jpeg', N'VIENTo Electric Air Blower 700W', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/power-air-blower.jpeg', N'VIENTo Electric Air Blower 700W', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/power-air-blower-infographic.jpeg', N'VIENTo Electric Air Blower 700W', 2, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Power', N'700 W', 0),
        (@ProductId, N'Speed', N'16,000 RPM', 1),
        (@ProductId, N'Air flow', N'2.8 m³/min', 2),
        (@ProductId, N'Voltage', N'220 V ~ 50 Hz', 3),
        (@ProductId, N'Weight', N'1.3 kg', 4),
        (@ProductId, N'Body', N'ABS housing', 5),
        (@ProductId, N'Continuous use', N'Up to 15–20 minutes, then let the motor cool', 6);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'High-speed 700 W motor, 16,000 RPM', 0),
        (@ProductId, N'Strong 2.8 m³/min airflow for fast cleaning', 1),
        (@ProductId, N'Lightweight 1.3 kg ergonomic design', 2),
        (@ProductId, N'Durable, high-quality ABS body', 3),
        (@ProductId, N'Ideal for home, car, workshop, electronics and garden cleaning', 4);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product viento-electric-air-blower-700w';
END
GO

-- Hand-Beaded Cushion Cover – Palm Tree
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-cushion-cover-palm-tree')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'cushion-covers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPG76PAPH9', @SellerId, @CategoryId, NULL, N'Hand-Beaded Cushion Cover – Palm Tree', 'beaded-cushion-cover-palm-tree',
         N'Ivory cushion cover with a hand-beaded green and brown palm tree.',
         N'Each cover is beaded by hand onto an ivory base to form a tall coconut palm in shades of green and brown. It adds a relaxed coastal feel to a sofa, bed or reading corner and makes a distinctive housewarming gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-CUSH-PALM', 2399.00, 1899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 18, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 18, 18, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-cushion-palm.jpeg', N'Hand-Beaded Cushion Cover – Palm Tree', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'40 × 40 cm (16 × 16 in)', 0),
        (@ProductId, N'Material', N'Glass beads on cotton backing', 1),
        (@ProductId, N'Closure', N'Concealed zip', 2),
        (@ProductId, N'Care', N'Spot clean or dry clean only', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded palm tree motif', 0),
        (@ProductId, N'Ivory beaded base', 1),
        (@ProductId, N'Concealed zip closure', 2),
        (@ProductId, N'Cover only, insert not included', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-cushion-cover-palm-tree';
END
GO

-- Hand-Beaded Cushion Cover – Coral
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-cushion-cover-coral')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'cushion-covers');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP2JQATGZ5', @SellerId, @CategoryId, NULL, N'Hand-Beaded Cushion Cover – Coral', 'beaded-cushion-cover-coral',
         N'Sand and ivory beaded coral design with a fine bronze outline.',
         N'A branching coral pattern beaded in warm sand tones on an ivory base, edged with a fine bronze outline. The neutral palette suits modern and classic interiors alike.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-CUSH-CORAL', 2399.00, 1899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'coral';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'coral') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 22, 0, 5, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 22, 22, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-cushion-coral.jpeg', N'Hand-Beaded Cushion Cover – Coral', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'40 × 40 cm (16 × 16 in)', 0),
        (@ProductId, N'Material', N'Glass beads on cotton backing', 1),
        (@ProductId, N'Closure', N'Concealed zip', 2),
        (@ProductId, N'Care', N'Spot clean or dry clean only', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded coral motif', 0),
        (@ProductId, N'Neutral sand, ivory and bronze palette', 1),
        (@ProductId, N'Concealed zip closure', 2),
        (@ProductId, N'Cover only, insert not included', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-cushion-cover-coral';
END
GO

-- Beaded Round Placemat – Christmas Tree
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-christmas-tree')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPH6PY7JBZ', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Christmas Tree', 'beaded-placemat-christmas-tree',
         N'Festive red placemat with white beaded trees, a star and a dove.',
         N'A round red placemat hand-beaded with white Christmas trees, a star and a dove. Use it under dinner plates during the holidays or beneath a centrepiece. It also makes a cheerful festive gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-XMAS', 899.00, 699.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 40, 0, 10, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 40, 40, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-christmas.jpeg', N'Beaded Round Placemat – Christmas Tree', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded festive design', 0),
        (@ProductId, N'Red and white colourway', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Doubles as a centrepiece base', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-christmas-tree';
END
GO

-- Beaded Round Placemat – Emerald Serpent
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-emerald-serpent')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP94QYQK3R', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Emerald Serpent', 'beaded-placemat-emerald-serpent',
         N'Shimmering emerald bugle beads with a coiled gold serpent.',
         N'Emerald bugle beads form the base of this statement placemat, with a coiled serpent worked in gold beads. It brings a bold, luxurious look to dinner parties and festive tables.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-SERP', 1099.00, 899.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'emerald';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'emerald') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 25, 0, 6, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 25, 25, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-serpent.jpeg', N'Beaded Round Placemat – Emerald Serpent', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass bugle beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded emerald and gold design', 0),
        (@ProductId, N'Shimmering bugle-bead finish', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Statement piece for festive tables', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-emerald-serpent';
END
GO

-- Beaded Round Placemat – Ivory & Gold Fern
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-placemat-ivory-gold-fern')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPH5LH4HPL', @SellerId, @CategoryId, NULL, N'Beaded Round Placemat – Ivory & Gold Fern', 'beaded-placemat-ivory-gold-fern',
         N'Pearl-ivory beads with sweeping gold fern leaves.',
         N'An elegant round placemat in pearl-ivory beads with sweeping gold fern leaves. It suits weddings, festive dinners and everyday tables that need a little sparkle.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-PM-FERN', 999.00, 799.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'ivory';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'ivory') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 30, 0, 8, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 30, 30, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-placemat-fern-ivory.jpeg', N'Beaded Round Placemat – Ivory & Gold Fern', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Diameter', N'35 cm (14 in)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded gold fern motif', 0),
        (@ProductId, N'Pearl-ivory base', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Pairs with gold and white tableware', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-placemat-ivory-gold-fern';
END
GO

-- Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-table-set-black-gold-fern')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPPYGSUCAN', @SellerId, @CategoryId, NULL, N'Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)', 'beaded-table-set-black-gold-fern',
         N'Matching runner and four placemats in black with gold beaded fern leaves.',
         N'A coordinated dining set with one table runner and four rectangular placemats, each hand-beaded with gold fern leaves on a black base. It dresses a four-seater dining table in one go and makes a generous wedding or housewarming gift.',
         '6304', 5, 3, 7, 1, 0, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-SET-FERN', 5499.00, 4499.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'black';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'black') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 10, 0, 3, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 10, 10, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-table-set-fern-black.jpeg', N'Beaded Table Set – Black & Gold Fern (Runner + 4 Mats)', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Runner', N'90 × 35 cm', 0),
        (@ProductId, N'Placemats', N'45 × 30 cm each', 1),
        (@ProductId, N'Pieces', N'5', 2),
        (@ProductId, N'Material', N'Glass beads, felt backing', 3),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 4);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'1 table runner and 4 placemats', 0),
        (@ProductId, N'Hand-beaded gold fern motif on black', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Gift-ready set', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-table-set-black-gold-fern';
END
GO

-- Beaded Table Runner – Gold & Ivory Circles
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'beaded-table-runner-gold-circles')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'table-linen');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VPTJCX5T29', @SellerId, @CategoryId, NULL, N'Beaded Table Runner – Gold & Ivory Circles', 'beaded-table-runner-gold-circles',
         N'Interlinked gold and ivory beaded circles in a sculpted runner.',
         N'A sculpted table runner made from interlinked circles of gold and ivory beads. Lay it down the centre of a dining or console table under candles, vases or a festive centrepiece.',
         '6304', 5, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HD-RUN-GOLD', 2999.00, 2499.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'glass-beads';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 14, 0, 4, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 14, 14, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/decor-runner-gold-circles.jpeg', N'Beaded Table Runner – Gold & Ivory Circles', 0, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Size', N'100 × 35 cm (approx.)', 0),
        (@ProductId, N'Material', N'Glass beads, felt backing', 1),
        (@ProductId, N'Pieces', N'1', 2),
        (@ProductId, N'Care', N'Wipe with a damp cloth', 3);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'Hand-beaded interlinked circle design', 0),
        (@ProductId, N'Gold and ivory colourway', 1),
        (@ProductId, N'Felt-backed to protect tables', 2),
        (@ProductId, N'Sized for 4 to 6 seater tables', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product beaded-table-runner-gold-circles';
END
GO

-- Golden Bronze Thali Dinner Set (6 Pieces)
IF NOT EXISTS (SELECT 1 FROM [catalog].[Products] WHERE [Slug] = 'golden-bronze-thali-dinner-set-6-pieces')
BEGIN
    DECLARE @SellerId BIGINT = (SELECT [Id] FROM [sellers].[Sellers] WHERE [Slug] = 'viento-official');
    DECLARE @OwnerId BIGINT = (SELECT [OwnerUserId] FROM [sellers].[Sellers] WHERE [Id] = @SellerId);
    DECLARE @CategoryId INT = (SELECT [Id] FROM [catalog].[Categories] WHERE [Slug] = 'dinnerware');
    DECLARE @BrandId INT = (SELECT [Id] FROM [catalog].[Brands] WHERE [Slug] = 'viento');
    DECLARE @ProductId BIGINT, @VariantId BIGINT, @At DATETIME2 (3) = '2026-10-01T09:00:00';

    INSERT INTO [catalog].[Products]
        ([ProductCode], [SellerId], [CategoryId], [BrandId], [Name], [Slug], [ShortDescription], [Description], [HsnCode], [GstRate],
         [Status], [ReturnPolicyDays], [IsCodAllowed], [IsFeatured], [ImageNote], [SubmittedAt], [ApprovedAt], [CreatedAt], [CreatedBy])
    VALUES
        ('VP5RCWPDGR', @SellerId, @CategoryId, NULL, N'Golden Bronze Thali Dinner Set (6 Pieces)', 'golden-bronze-thali-dinner-set-6-pieces',
         N'Mirror-polished thali, glass, three katoris and a spoon with engraved floral detail.',
         N'Bring a touch of tradition to every meal. This six-piece dinner set includes a wide thali, a tall glass, three katoris and a serving spoon, each finished to a warm golden mirror polish with delicate engraved floral motifs. Each piece is finished by skilled artisans to blend tradition with minimalism, making the set as suited to festive feasts and gifting as it is to everyday dining.',
         '7418', 18, 3, 7, 1, 1, NULL, @At, @At, @At, @OwnerId);
    SET @ProductId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[ProductVariants] ([ProductId], [SellerId], [Sku], [Mrp], [SellingPrice], [WeightGrams], [SortOrder], [IsActive], [CreatedAt], [CreatedBy])
    VALUES (@ProductId, @SellerId, 'VNT-HK-THALI6', 3999.00, 2999.00, 500, 1, 1, @At, @OwnerId);
    SET @VariantId = SCOPE_IDENTITY();

    INSERT INTO [catalog].[VariantAttributeValues] ([VariantId], [AttributeId], [AttributeValueId])
    SELECT @VariantId, v.[AttributeId], v.[Id]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold';
    UPDATE [catalog].[ProductVariants] SET [VariantText] = (SELECT [Value] FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId] WHERE a.[Code] = 'colour' AND v.[Slug] = 'gold') WHERE [Id] = @VariantId;

    INSERT INTO [catalog].[ProductAttributeValues] ([ProductId], [AttributeValueId], [AttributeId])
    SELECT @ProductId, v.[Id], v.[AttributeId]
    FROM [catalog].[AttributeValues] v JOIN [catalog].[Attributes] a ON a.[Id] = v.[AttributeId]
    WHERE a.[Code] = 'material' AND v.[Slug] = 'bronze-finish';

    INSERT INTO [inventory].[Stock] ([VariantId], [SellerId], [OnHand], [Reserved], [LowStockThreshold], [UpdatedAt], [UpdatedBy])
    VALUES (@VariantId, @SellerId, 24, 0, 6, @At, @OwnerId);
    INSERT INTO [inventory].[StockMovements] ([VariantId], [Qty], [OnHandAfter], [Reason], [Note], [ByUserId], [At])
    VALUES (@VariantId, 24, 24, 1, N'Opening stock (seed).', @OwnerId, @At);

    INSERT INTO [catalog].[ProductImages] ([ProductId], [Url], [AltText], [SortOrder], [CreatedAt], [CreatedBy])
    VALUES
        (@ProductId, N'/images/products/kitchen-thali-set.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 0, @At, @OwnerId),
        (@ProductId, N'/images/products/kitchen-thali-serving.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 1, @At, @OwnerId),
        (@ProductId, N'/images/products/kitchen-thali-artisan.jpeg', N'Golden Bronze Thali Dinner Set (6 Pieces)', 2, @At, @OwnerId);

    INSERT INTO [catalog].[ProductSpecs] ([ProductId], [Label], [Value], [SortOrder])
    VALUES
        (@ProductId, N'Pieces', N'6', 0),
        (@ProductId, N'Contents', N'Thali, glass, 3 katoris, spoon', 1),
        (@ProductId, N'Material', N'Bronze (Kansa)', 2),
        (@ProductId, N'Finish', N'Mirror polish with engraved motifs', 3),
        (@ProductId, N'Care', N'Hand wash with mild soap and dry immediately', 4);

    INSERT INTO [catalog].[ProductHighlights] ([ProductId], [Text], [SortOrder])
    VALUES
        (@ProductId, N'6 pieces: 1 thali, 1 glass, 3 katoris, 1 spoon', 0),
        (@ProductId, N'Warm golden mirror-polish finish', 1),
        (@ProductId, N'Engraved floral motifs by skilled artisans', 2),
        (@ProductId, N'Ideal for festive dining and gifting', 3);

    INSERT INTO [catalog].[ProductStatusHistory] ([ProductId], [FromStatus], [ToStatus], [Reason], [ByUserId], [At])
    VALUES (@ProductId, NULL, 3, N'Imported from the original VIENTo catalogue.', @OwnerId, @At);

    EXEC [catalog].[usp_Product_RefreshListing] @ProductId = @ProductId;
    PRINT N'Seeded product golden-bronze-thali-dinner-set-6-pieces';
END
GO
