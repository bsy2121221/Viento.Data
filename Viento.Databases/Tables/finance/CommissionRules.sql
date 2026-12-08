-- How much commission VIENTO keeps on a sale. Scope: 1 = Default (every sale), 2 = Category (CategoryId; also applies
-- to its sub-categories unless they have their own rule), 3 = Seller (SellerId; CategoryId optional = that seller in
-- that category only).
-- The rule used for an order line is the most specific one active on the day the order was placed:
-- seller + category > seller > category (nearest in the tree) > catalog.Categories.CommissionPercent > default.
-- Percent applies to the line value; FixedFee is charged once per seller order (from the seller rule, else the default
-- rule). EffectiveTo is exclusive (NULL = open ended).
CREATE TABLE [finance].[CommissionRules]
(
    [Id]            INT             IDENTITY (1, 1) NOT NULL,
    [Scope]         TINYINT         NOT NULL,
    [CategoryId]    INT             NULL,
    [SellerId]      BIGINT          NULL,
    [Percent]       DECIMAL (5, 2)  NOT NULL,
    [FixedFee]      DECIMAL (12, 2) NOT NULL CONSTRAINT [DF_CommissionRules_FixedFee] DEFAULT (0),
    [EffectiveFrom] DATETIME2 (3)   NOT NULL,
    [EffectiveTo]   DATETIME2 (3)   NULL,
    [IsActive]      BIT             NOT NULL CONSTRAINT [DF_CommissionRules_IsActive] DEFAULT (1),
    [Note]          NVARCHAR (300)  NULL,
    [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CommissionRules_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]     BIGINT          NULL,
    [UpdatedAt]     DATETIME2 (3)   NULL,
    [UpdatedBy]     BIGINT          NULL,
    [RowVer]        ROWVERSION      NOT NULL,
    CONSTRAINT [PK_CommissionRules] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_CommissionRules_Categories] FOREIGN KEY ([CategoryId]) REFERENCES [catalog].[Categories] ([Id]),
    CONSTRAINT [FK_CommissionRules_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [CK_CommissionRules_Scope] CHECK (([Scope] = 1 AND [CategoryId] IS NULL AND [SellerId] IS NULL)
                                              OR ([Scope] = 2 AND [CategoryId] IS NOT NULL AND [SellerId] IS NULL)
                                              OR ([Scope] = 3 AND [SellerId] IS NOT NULL)),
    CONSTRAINT [CK_CommissionRules_Amounts] CHECK ([Percent] BETWEEN 0 AND 50 AND [FixedFee] BETWEEN 0 AND 10000),
    CONSTRAINT [CK_CommissionRules_Dates] CHECK ([EffectiveTo] IS NULL OR [EffectiveTo] > [EffectiveFrom])
);
GO

CREATE NONCLUSTERED INDEX [IX_CommissionRules_Scope]
    ON [finance].[CommissionRules] ([Scope] ASC, [SellerId] ASC, [CategoryId] ASC, [EffectiveFrom] DESC);
GO
