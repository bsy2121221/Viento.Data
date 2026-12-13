-- Messages sent from the storefront "Contact us" form (signed in or not). Each one emails the admin inbox
-- (setting support.adminInboxEmail) and shows in the admins' notification bell.
-- Status: 1 = New, 2 = Handled. UserId is set when the visitor was signed in. IP stored as an HMAC hash only.
CREATE TABLE [support].[ContactMessages]
(
    [Id]            BIGINT          IDENTITY (1, 1) NOT NULL,
    [Name]          NVARCHAR (150)  NOT NULL,
    [Email]         NVARCHAR (256)  NOT NULL,
    [Phone]         VARCHAR (20)    NULL,
    [Subject]       NVARCHAR (200)  NOT NULL,
    [Message]       NVARCHAR (4000) NOT NULL,
    [UserId]        BIGINT          NULL,
    [Status]        TINYINT         NOT NULL CONSTRAINT [DF_ContactMessages_Status] DEFAULT (1),
    [IpHash]        CHAR (64)       NULL,
    [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ContactMessages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [HandledAt]     DATETIME2 (3)   NULL,
    [HandledBy]     BIGINT          NULL,
    CONSTRAINT [PK_ContactMessages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [CK_ContactMessages_Status] CHECK ([Status] IN (1, 2))
);
GO

CREATE NONCLUSTERED INDEX [IX_ContactMessages_Status_CreatedAt]
    ON [support].[ContactMessages] ([Status] ASC, [CreatedAt] DESC);
GO
