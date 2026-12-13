-- External sign-in providers linked to a user: Provider 1 = Google, 2 = Facebook.
-- ProviderKey is the provider's stable user id (Google "sub", Facebook app-scoped user id), never the email.
-- Email is the address the provider reported when the login was linked (for support only).
CREATE TABLE [identity].[UserLogins]
(
    [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
    [UserId]      BIGINT         NOT NULL,
    [Provider]    TINYINT        NOT NULL,
    [ProviderKey] VARCHAR (128)  NOT NULL,
    [Email]       NVARCHAR (256) NULL,
    [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_UserLogins_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [LastUsedAt]  DATETIME2 (3)  NULL,
    CONSTRAINT [PK_UserLogins] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_UserLogins_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_UserLogins_Provider_Key] UNIQUE NONCLUSTERED ([Provider] ASC, [ProviderKey] ASC),
    CONSTRAINT [CK_UserLogins_Provider] CHECK ([Provider] IN (1, 2))
);
GO

CREATE NONCLUSTERED INDEX [IX_UserLogins_User]
    ON [identity].[UserLogins] ([UserId] ASC);
GO
