-- Seed (Phase 6): the reviews.manage admin permission (moderate reviews and product questions), granted to Admin (3)
-- and SuperAdmin (4). Insert-only: safe to re-run. Admins must sign in again to get it in their token.
MERGE [identity].[Permissions] AS t
USING (VALUES ('reviews.manage', N'Moderate product reviews and questions')) AS s ([Code], [Description])
ON t.[Code] = s.[Code]
WHEN NOT MATCHED THEN INSERT ([Code], [Description]) VALUES (s.[Code], s.[Description]);
GO

INSERT INTO [identity].[RolePermissions] ([RoleId], [PermissionId])
SELECT r.[RoleId], p.[Id]
FROM [identity].[Permissions] p
CROSS JOIN (VALUES (3), (4)) AS r ([RoleId])
WHERE p.[Code] = 'reviews.manage'
  AND NOT EXISTS (SELECT 1 FROM [identity].[RolePermissions] rp WHERE rp.[RoleId] = r.[RoleId] AND rp.[PermissionId] = p.[Id]);
GO
