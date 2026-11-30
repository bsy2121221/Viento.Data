-- Discount coupons. Type: 1 = Flat (Value rupees off), 2 = Percent (Value % off, capped by MaxDiscount),
-- 3 = FreeShipping (shipping waived on the seller orders the coupon applies to; Value = 0).
-- FundedBy: 1 = Platform (VIENTO pays the discount), 2 = Seller (SellerId pays; applies only to that seller's items).
-- Scope (optional, all must match when set): promotions.CouponCategories, CouponProducts, CouponSellers.
-- MinOrderValue is checked against the eligible items' total. UsedCount is kept by usp_CouponUsage_Record (with a lock)
-- so TotalLimit cannot be exceeded by parallel COD orders. IsPublic = 1 lists the coupon under "Available offers".
CREATE TABLE [promotions].[Coupons]
(
    [Id]            INT             IDENTITY (1, 1) NOT NULL,
    [Code]          VARCHAR (30)    NOT NULL,
    [Title]         NVARCHAR (100)  NOT NULL,
    [Description]   NVARCHAR (300)  NULL,
    [Type]          TINYINT         NOT NULL,
    [Value]         DECIMAL (12, 2) NOT NULL,
    [MaxDiscount]   DECIMAL (12, 2) NULL,
    [MinOrderValue] DECIMAL (12, 2) NOT NULL CONSTRAINT [DF_Coupons_MinOrderValue] DEFAULT (0),
    [StartsAt]      DATETIME2 (3)   NOT NULL,
    [EndsAt]        DATETIME2 (3)   NULL,
    [TotalLimit]    INT             NULL,
    [PerUserLimit]  INT             NULL,
    [UsedCount]     INT             NOT NULL CONSTRAINT [DF_Coupons_UsedCount] DEFAULT (0),
    [FundedBy]      TINYINT         NOT NULL CONSTRAINT [DF_Coupons_FundedBy] DEFAULT (1),
    [SellerId]      BIGINT          NULL,
    [IsPublic]      BIT             NOT NULL CONSTRAINT [DF_Coupons_IsPublic] DEFAULT (1),
    [IsActive]      BIT             NOT NULL CONSTRAINT [DF_Coupons_IsActive] DEFAULT (1),
    [CreatedAt]     DATETIME2 (3)   NOT NULL CONSTRAINT [DF_Coupons_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    [CreatedBy]     BIGINT          NULL,
    [UpdatedAt]     DATETIME2 (3)   NULL,
    [UpdatedBy]     BIGINT          NULL,
    [RowVer]        ROWVERSION      NOT NULL,
    CONSTRAINT [PK_Coupons] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_Coupons_Sellers] FOREIGN KEY ([SellerId]) REFERENCES [sellers].[Sellers] ([Id]),
    CONSTRAINT [UQ_Coupons_Code] UNIQUE NONCLUSTERED ([Code] ASC),
    CONSTRAINT [CK_Coupons_Code] CHECK (LEN([Code]) BETWEEN 3 AND 30 AND [Code] NOT LIKE '%[^A-Z0-9_-]%'),
    CONSTRAINT [CK_Coupons_Type] CHECK ([Type] BETWEEN 1 AND 3),
    CONSTRAINT [CK_Coupons_Value] CHECK (([Type] = 1 AND [Value] > 0) OR ([Type] = 2 AND [Value] > 0 AND [Value] <= 90) OR ([Type] = 3 AND [Value] = 0)),
    CONSTRAINT [CK_Coupons_MaxDiscount] CHECK ([MaxDiscount] IS NULL OR [MaxDiscount] > 0),
    CONSTRAINT [CK_Coupons_MinOrderValue] CHECK ([MinOrderValue] >= 0),
    CONSTRAINT [CK_Coupons_Dates] CHECK ([EndsAt] IS NULL OR [EndsAt] > [StartsAt]),
    CONSTRAINT [CK_Coupons_Limits] CHECK (([TotalLimit] IS NULL OR [TotalLimit] > 0) AND ([PerUserLimit] IS NULL OR [PerUserLimit] > 0)),
    CONSTRAINT [CK_Coupons_Funding] CHECK (([FundedBy] = 1 AND [SellerId] IS NULL) OR ([FundedBy] = 2 AND [SellerId] IS NOT NULL))
);
GO

CREATE NONCLUSTERED INDEX [IX_Coupons_Seller]
    ON [promotions].[Coupons] ([SellerId] ASC)
    INCLUDE ([IsActive], [StartsAt], [EndsAt])
    WHERE ([SellerId] IS NOT NULL);
GO
