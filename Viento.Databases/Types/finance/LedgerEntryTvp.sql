-- The ledger entries for one seller order, calculated by the API (finance.usp_Ledger_PostSellerOrder).
CREATE TYPE [finance].[LedgerEntryTvp] AS TABLE
(
    [EntryType]   TINYINT         NOT NULL,
    [Amount]      DECIMAL (12, 2) NOT NULL,
    [Description] NVARCHAR (300)  NOT NULL
);
GO
