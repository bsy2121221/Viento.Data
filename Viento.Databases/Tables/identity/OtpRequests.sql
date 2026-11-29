-- One row per OTP sent. Only an HMAC-SHA256 hash of the OTP is stored, never the OTP itself.
-- Purpose: 1 = CustomerLogin, 2 = SellerSignup, 3 = SellerLogin, 4 = ChangeMobile, 5 = AdminLogin.
-- UserId is set when the OTP is for a known user (admin 2-step login).
CREATE TABLE [identity].[OtpRequests]
(
    [Id]          UNIQUEIDENTIFIER NOT NULL,
    [MobileE164]  VARCHAR (16)     NOT NULL,
    [Purpose]     TINYINT          NOT NULL,
    [UserId]      BIGINT           NULL,
    [OtpHash]     CHAR (64)        NOT NULL,
    [ExpiresAt]   DATETIME2 (3)    NOT NULL,
    [Attempts]    TINYINT          NOT NULL CONSTRAINT [DF_OtpRequests_Attempts] DEFAULT (0),
    [MaxAttempts] TINYINT          NOT NULL CONSTRAINT [DF_OtpRequests_MaxAttempts] DEFAULT (5),
    [ConsumedAt]  DATETIME2 (3)    NULL,
    [SupersededAt] DATETIME2 (3)   NULL,
    [IpHash]      CHAR (64)        NULL,
    [CreatedAt]   DATETIME2 (3)    NOT NULL CONSTRAINT [DF_OtpRequests_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_OtpRequests] PRIMARY KEY NONCLUSTERED ([Id] ASC),
    CONSTRAINT [FK_OtpRequests_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [CK_OtpRequests_Purpose] CHECK ([Purpose] BETWEEN 1 AND 5)
);
GO

-- Clustered on time so old rows can be purged cheaply and rate-limit lookups are range scans.
CREATE CLUSTERED INDEX [CIX_OtpRequests_CreatedAt]
    ON [identity].[OtpRequests] ([CreatedAt] ASC);
GO

CREATE NONCLUSTERED INDEX [IX_OtpRequests_Mobile]
    ON [identity].[OtpRequests] ([MobileE164] ASC, [CreatedAt] DESC)
    INCLUDE ([Purpose], [ConsumedAt], [SupersededAt]);
GO

CREATE NONCLUSTERED INDEX [IX_OtpRequests_IpHash]
    ON [identity].[OtpRequests] ([IpHash] ASC, [CreatedAt] DESC)
    WHERE ([IpHash] IS NOT NULL);
GO
