-- One-time links sent by email: Purpose 1 = password reset, 2 = email verification.
-- Only the SHA-256 hash of the token is stored; the token itself exists only in the email.
-- A new token of the same purpose cancels the user's earlier unused ones. Used or expired tokens never work again.
CREATE TABLE [identity].[UserTokens]
(
    [Id]        BIGINT         IDENTITY (1, 1) NOT NULL,
    [UserId]    BIGINT         NOT NULL,
    [Purpose]   TINYINT        NOT NULL,
    [TokenHash] CHAR (64)      NOT NULL,
    [Email]     NVARCHAR (256) NOT NULL,
    [ExpiresAt] DATETIME2 (3)  NOT NULL,
    [UsedAt]    DATETIME2 (3)  NULL,
    [IpHash]    CHAR (64)      NULL,
    [CreatedAt] DATETIME2 (3)  NOT NULL CONSTRAINT [DF_UserTokens_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_UserTokens] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_UserTokens_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_UserTokens_TokenHash] UNIQUE NONCLUSTERED ([TokenHash] ASC),
    CONSTRAINT [CK_UserTokens_Purpose] CHECK ([Purpose] IN (1, 2))
);
GO

CREATE NONCLUSTERED INDEX [IX_UserTokens_User_Purpose]
    ON [identity].[UserTokens] ([UserId] ASC, [Purpose] ASC, [CreatedAt] DESC);
GO
