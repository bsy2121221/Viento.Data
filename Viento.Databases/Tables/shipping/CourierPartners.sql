-- Master: courier companies. Used for self-shipped parcels (the seller picks the courier and types the AWB) and to
-- show tracking links. TrackingUrlTemplate contains {awb}, replaced with the AWB number.
CREATE TABLE [shipping].[CourierPartners]
(
    [Id]                  INT            IDENTITY (1, 1) NOT NULL,
    [Code]                VARCHAR (30)   NOT NULL,
    [Name]                NVARCHAR (100) NOT NULL,
    [TrackingUrlTemplate] NVARCHAR (300) NULL,
    [IsActive]            BIT            NOT NULL CONSTRAINT [DF_CourierPartners_IsActive] DEFAULT (1),
    [SortOrder]           INT            NOT NULL CONSTRAINT [DF_CourierPartners_SortOrder] DEFAULT (0),
    CONSTRAINT [PK_CourierPartners] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [UQ_CourierPartners_Code] UNIQUE NONCLUSTERED ([Code] ASC)
);
GO
