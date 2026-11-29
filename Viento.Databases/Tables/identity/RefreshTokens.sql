-- Refresh tokens, stored as SHA-256 hashes. Rotated on every use: the old row gets RevokedAt + ReplacedByHash.
-- Re-use of an already rotated token (outside a short grace window) revokes every session of that user.
CREATE TABLE [identity].[RefreshTokens]
(
    [Id]             BIGINT         IDENTITY (1, 1) NOT NULL,
    [UserId]         BIGINT         NOT NULL,
    [TokenHash]      CHAR (64)      NOT NULL,
    [ExpiresAt]      DATETIME2 (3)  NOT NULL,
    [CreatedAt]      DATETIME2 (3)  NOT NULL CONSTRAINT [DF_RefreshTokens_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [RevokedAt]      DATETIME2 (3)  NULL,
    [RevokedReason]  VARCHAR (30)   NULL,
    [ReplacedByHash] CHAR (64)      NULL,
    [DeviceInfo]     NVARCHAR (256) NULL,
    [IpHash]         CHAR (64)      NULL,
    CONSTRAINT [PK_RefreshTokens] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_RefreshTokens_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [UQ_RefreshTokens_TokenHash] UNIQUE NONCLUSTERED ([TokenHash] ASC)
);
GO

CREATE NONCLUSTERED INDEX [IX_RefreshTokens_User_Active]
    ON [identity].[RefreshTokens] ([UserId] ASC)
    WHERE ([RevokedAt] IS NULL);
GO
