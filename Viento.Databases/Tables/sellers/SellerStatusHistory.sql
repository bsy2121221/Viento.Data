-- Every seller status change, with who made it and why. FromStatus is NULL for the row written on creation.
CREATE TABLE [sellers].[SellerStatusHistory]
(
    [Id]         BIGINT          IDENTITY (1, 1) NOT NULL,
    [SellerId]   BIGINT          NOT NULL,
    [FromStatus] TINYINT         NULL,
    [ToStatus]   TINYINT         NOT NULL,
    [Reason]     NVARCHAR (1000) NULL,
    [ByUserId]   BIGINT          NULL,
    [At]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_SellerStatusHistory_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_SellerStatusHistory] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_SellerStatusHistory_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_SellerStatusHistory_Seller]
    ON [sellers].[SellerStatusHistory] ([SellerId] ASC, [At] DESC);
GO
