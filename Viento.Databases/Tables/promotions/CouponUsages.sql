-- One row per order that used a coupon. DiscountAmount includes waived shipping for free-shipping coupons.
-- IsReversed is set when the whole order is cancelled (Phase 5), so the use no longer counts against the limits.
CREATE TABLE [promotions].[CouponUsages]
(
    [Id]             BIGINT          IDENTITY (1, 1) NOT NULL,
    [CouponId]       INT             NOT NULL,
    [UserId]         BIGINT          NOT NULL,
    [OrderId]        BIGINT          NOT NULL,
    [DiscountAmount] DECIMAL (12, 2) NOT NULL,
    [IsReversed]     BIT             NOT NULL CONSTRAINT [DF_CouponUsages_IsReversed] DEFAULT (0),
    [UsedAt]         DATETIME2 (3)   NOT NULL CONSTRAINT [DF_CouponUsages_UsedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_CouponUsages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_CouponUsages_Coupons] FOREIGN KEY ([CouponId]) REFERENCES [promotions].[Coupons] ([Id]),
    CONSTRAINT [FK_CouponUsages_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id]),
    CONSTRAINT [FK_CouponUsages_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [UQ_CouponUsages_CouponOrder] UNIQUE NONCLUSTERED ([CouponId] ASC, [OrderId] ASC),
    CONSTRAINT [CK_CouponUsages_Amount] CHECK ([DiscountAmount] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IX_CouponUsages_CouponUser]
    ON [promotions].[CouponUsages] ([CouponId] ASC, [UserId] ASC)
    WHERE ([IsReversed] = 0);
GO
