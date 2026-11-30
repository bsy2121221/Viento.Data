-- Seed (Phase 4): the promotions.manage admin permission (granted to Admin and SuperAdmin) and three sample
-- platform coupons for testing. Safe to re-run: rows are inserted only when missing.
-- Admins must sign in again after this runs so their token carries the new permission.
IF NOT EXISTS (SELECT 1 FROM [identity].[Permissions] WHERE [Code] = 'promotions.manage')
    INSERT INTO [identity].[Permissions] ([Code], [Description]) VALUES ('promotions.manage', N'Create and manage coupons');
GO

INSERT INTO [identity].[RolePermissions] ([RoleId], [PermissionId])
SELECT r.[RoleId], p.[Id]
FROM [identity].[Permissions] p
CROSS JOIN (VALUES (3), (4)) AS r ([RoleId])
WHERE p.[Code] = 'promotions.manage'
  AND NOT EXISTS (SELECT 1 FROM [identity].[RolePermissions] rp WHERE rp.[RoleId] = r.[RoleId] AND rp.[PermissionId] = p.[Id]);
GO

-- Sample coupons (platform funded, public). Change or deactivate them from Admin > Coupons.
INSERT INTO [promotions].[Coupons] ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [StartsAt], [EndsAt],
                                    [TotalLimit], [PerUserLimit], [FundedBy], [IsPublic], [IsActive])
SELECT s.[Code], s.[Title], s.[Description], s.[Type], s.[Value], s.[MaxDiscount], s.[MinOrderValue], SYSUTCDATETIME(), NULL,
       s.[TotalLimit], s.[PerUserLimit], 1, 1, 1
FROM (VALUES
    ('WELCOME100', N'₹100 off your order', N'Flat ₹100 off on orders of ₹999 or more.', 1, 100.00, NULL, 999.00, NULL, 1),
    ('SAVE10',     N'10% off, up to ₹500', N'10% off on orders of ₹1,500 or more. Maximum discount ₹500.', 2, 10.00, 500.00, 1500.00, 1000, 3),
    ('FREESHIP',   N'Free delivery',       N'Free delivery on any order.', 3, 0.00, NULL, 0.00, NULL, NULL)
) AS s ([Code], [Title], [Description], [Type], [Value], [MaxDiscount], [MinOrderValue], [TotalLimit], [PerUserLimit])
WHERE NOT EXISTS (SELECT 1 FROM [promotions].[Coupons] c WHERE c.[Code] = s.[Code]);
GO
