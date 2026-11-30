-- Address snapshot for an order (copied fields, not a link to people.Addresses, so later edits do not change the order).
-- Type: 1 = Shipping, 2 = Billing (Release 1 stores the shipping address only; billing = shipping).
CREATE TABLE [ordering].[OrderAddresses]
(
    [Id]            BIGINT         IDENTITY (1, 1) NOT NULL,
    [OrderId]       BIGINT         NOT NULL,
    [Type]          TINYINT        NOT NULL,
    [ContactName]   NVARCHAR (150) NOT NULL,
    [ContactMobile] VARCHAR (16)   NOT NULL,
    [Line1]         NVARCHAR (200) NOT NULL,
    [Line2]         NVARCHAR (200) NULL,
    [Landmark]      NVARCHAR (100) NULL,
    [City]          NVARCHAR (100) NOT NULL,
    [StateName]     NVARCHAR (100) NOT NULL,
    [StateCode]     VARCHAR (5)    NOT NULL,
    [Pincode]       CHAR (6)       NOT NULL,
    [CountryCode]   CHAR (2)       NOT NULL CONSTRAINT [DF_OrderAddresses_CountryCode] DEFAULT ('IN'),
    CONSTRAINT [PK_OrderAddresses] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_OrderAddresses_Orders] FOREIGN KEY ([OrderId]) REFERENCES [ordering].[Orders] ([Id]),
    CONSTRAINT [UQ_OrderAddresses_OrderType] UNIQUE NONCLUSTERED ([OrderId] ASC, [Type] ASC),
    CONSTRAINT [CK_OrderAddresses_Type] CHECK ([Type] IN (1, 2))
);
GO
