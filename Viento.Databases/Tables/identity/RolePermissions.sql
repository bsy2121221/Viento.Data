-- (link) Which permissions each role grants.
CREATE TABLE [identity].[RolePermissions]
(
    [RoleId]       TINYINT  NOT NULL,
    [PermissionId] SMALLINT NOT NULL,
    CONSTRAINT [PK_RolePermissions] PRIMARY KEY CLUSTERED ([RoleId] ASC, [PermissionId] ASC),
    CONSTRAINT [FK_RolePermissions_Roles] FOREIGN KEY ([RoleId]) REFERENCES [identity].[Roles] ([Id]),
    CONSTRAINT [FK_RolePermissions_Permissions] FOREIGN KEY ([PermissionId]) REFERENCES [identity].[Permissions] ([Id])
);
GO
