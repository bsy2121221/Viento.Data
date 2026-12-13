-- Every sign-in attempt, successful or not. Method: 1 = Otp, 2 = Password, 3 = Refresh, 4 = Logout, 5 = Google, 6 = Facebook.
-- IP addresses are stored as HMAC hashes, never in clear text.
CREATE TABLE [identity].[LoginAudit]
(
    [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
    [UserId]        BIGINT         NULL,
    [Identifier]    NVARCHAR (256) NULL,
    [Method]        TINYINT        NOT NULL,
    [Success]       BIT            NOT NULL,
    [FailureReason] VARCHAR (50)   NULL,
    [IpHash]        CHAR (64)      NULL,
    [UserAgent]     NVARCHAR (256) NULL,
    [At]            DATETIME2 (3)  NOT NULL CONSTRAINT [DF_LoginAudit_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_LoginAudit] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_LoginAudit_Method] CHECK ([Method] BETWEEN 1 AND 6)
);
GO

CREATE NONCLUSTERED INDEX [IX_LoginAudit_User]
    ON [identity].[LoginAudit] ([UserId] ASC, [At] DESC)
    WHERE ([UserId] IS NOT NULL);
GO
