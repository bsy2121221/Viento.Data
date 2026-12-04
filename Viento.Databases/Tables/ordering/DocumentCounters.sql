-- Running numbers for GST documents: one series per seller, document type and financial year (April-March, India time).
-- DocType: 'IN' = tax invoice, 'CN' = credit note. FinancialYear: '2627' = 1 Apr 2026 - 31 Mar 2027.
CREATE TABLE [ordering].[DocumentCounters]
(
    [SellerId]      BIGINT   NOT NULL,
    [DocType]       CHAR (2) NOT NULL,
    [FinancialYear] CHAR (4) NOT NULL,
    [LastNumber]    INT      NOT NULL,
    CONSTRAINT [PK_DocumentCounters] PRIMARY KEY CLUSTERED ([SellerId] ASC, [DocType] ASC, [FinancialYear] ASC),
    CONSTRAINT [CK_DocumentCounters_DocType] CHECK ([DocType] IN ('IN', 'CN'))
);
GO
