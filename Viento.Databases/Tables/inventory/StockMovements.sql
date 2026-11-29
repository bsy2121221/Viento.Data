-- Every stock change, so the on-hand quantity can always be explained.
-- Reason: 1 = Initial, 2 = Restock, 3 = Adjustment, 4 = Order, 5 = Cancellation, 6 = Return.
-- RefType / RefId point at the source document (e.g. 'Order', 1234) once ordering exists.
CREATE TABLE [inventory].[StockMovements]
(
    [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
    [VariantId]   BIGINT         NOT NULL,
    [Qty]         INT            NOT NULL,
    [OnHandAfter] INT            NOT NULL,
    [Reason]      TINYINT        NOT NULL,
    [RefType]     VARCHAR (30)   NULL,
    [RefId]       BIGINT         NULL,
    [Note]        NVARCHAR (200) NULL,
    [ByUserId]    BIGINT         NULL,
    [At]          DATETIME2 (3)  NOT NULL CONSTRAINT [DF_StockMovements_At] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_StockMovements] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_StockMovements_Stock] FOREIGN KEY ([VariantId]) REFERENCES [inventory].[Stock] ([VariantId]),
    CONSTRAINT [CK_StockMovements_Reason] CHECK ([Reason] BETWEEN 1 AND 6)
);
GO

CREATE NONCLUSTERED INDEX [IX_StockMovements_Variant]
    ON [inventory].[StockMovements] ([VariantId] ASC, [At] DESC);
GO
