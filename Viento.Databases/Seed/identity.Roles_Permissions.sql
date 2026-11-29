-- Seed: roles, admin permissions and which role grants what. Safe to re-run.
-- Role names must match Viento.Auth.Authorization.Roles.
MERGE [identity].[Roles] AS t
USING (VALUES
    (1, 'Customer',   N'Buys on the marketplace'),
    (2, 'Seller',     N'Sells on the marketplace (after KYC approval)'),
    (3, 'Admin',      N'Runs the marketplace'),
    (4, 'SuperAdmin', N'Admin who can also manage other admins')
) AS s ([Id], [Name], [Description])
ON t.[Id] = s.[Id]
WHEN MATCHED THEN UPDATE SET [Name] = s.[Name], [Description] = s.[Description]
WHEN NOT MATCHED THEN INSERT ([Id], [Name], [Description]) VALUES (s.[Id], s.[Name], s.[Description]);
GO

MERGE [identity].[Permissions] AS t
USING (VALUES
    ('users.manage',     N'View and block customers'),
    ('admins.manage',    N'Create and manage admin accounts'),
    ('sellers.review',   N'Review, approve, reject and suspend sellers'),
    ('catalog.manage',   N'Manage categories, brands and attributes'),
    ('catalog.approve',  N'Approve or reject seller products'),
    ('orders.manage',    N'View and manage all orders'),
    ('returns.manage',   N'Handle returns and refunds'),
    ('finance.view',     N'View commission, ledger and settlements'),
    ('finance.payout',   N'Generate settlements and mark payouts paid'),
    ('content.manage',   N'Manage banners, home sections and pages'),
    ('support.manage',   N'Handle support tickets'),
    ('reports.view',     N'View dashboards and reports'),
    ('settings.manage',  N'Change platform settings')
) AS s ([Code], [Description])
ON t.[Code] = s.[Code]
WHEN MATCHED THEN UPDATE SET [Description] = s.[Description]
WHEN NOT MATCHED THEN INSERT ([Code], [Description]) VALUES (s.[Code], s.[Description]);
GO

-- SuperAdmin: everything. Admin: everything except managing admins, payouts and settings.
MERGE [identity].[RolePermissions] AS t
USING
(
    SELECT 4 AS [RoleId], p.[Id] AS [PermissionId] FROM [identity].[Permissions] p
    UNION ALL
    SELECT 3, p.[Id] FROM [identity].[Permissions] p WHERE p.[Code] NOT IN ('admins.manage', 'finance.payout', 'settings.manage')
) AS s
ON t.[RoleId] = s.[RoleId] AND t.[PermissionId] = s.[PermissionId]
WHEN NOT MATCHED BY TARGET THEN INSERT ([RoleId], [PermissionId]) VALUES (s.[RoleId], s.[PermissionId])
WHEN NOT MATCHED BY SOURCE AND t.[RoleId] IN (3, 4) THEN DELETE;
GO
