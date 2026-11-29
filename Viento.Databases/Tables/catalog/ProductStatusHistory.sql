-- Moderation trail: every product status change, who made it and why. FromStatus is NULL on creation.
CREATE TABLE [catalog].[ProductStatusHistory]
(
    [Id]         BIGINT          IDENTITY (1, 1) NOT NULL,
    [ProductId]  BIGINT          NOT NULL,
    [FromStatus] TINYINT         NULL,
    [ToStatus]   TINYINT         NOT NULL,
    [Reason]     NVARCHAR (1000) NULL,
    [ByUserId]   BIGINT          NULL,
    [At]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_ProductStatusHistory_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_ProductStatusHistory] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ProductStatusHistory_Products] FOREIGN KEY ([ProductId]) REFERENCES [catalog].[Products] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ProductStatusHistory_Product]
    ON [catalog].[ProductStatusHistory] ([ProductId] ASC, [At] DESC);
GO
