-- Ordered text rows: product specs (Label + Value) and highlights (Label only).
CREATE TYPE [catalog].[TextPairTvp] AS TABLE
(
    [Ordinal] INT            NOT NULL,
    [Label]   NVARCHAR (200) NOT NULL,
    [Value]   NVARCHAR (300) NULL,
    PRIMARY KEY ([Ordinal])
);
GO
