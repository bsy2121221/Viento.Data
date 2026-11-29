-- (link) Roles held by each user. A user can be both a Customer and a Seller.
CREATE TABLE [identity].[UserRoles]
(
    [UserId]    BIGINT        NOT NULL,
    [RoleId]    TINYINT       NOT NULL,
    [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_UserRoles_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy] BIGINT        NULL,
    CONSTRAINT [PK_UserRoles] PRIMARY KEY CLUSTERED ([UserId] ASC, [RoleId] ASC),
    CONSTRAINT [FK_UserRoles_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [FK_UserRoles_Roles] FOREIGN KEY ([RoleId]) REFERENCES [identity].[Roles] ([Id])
);
GO
