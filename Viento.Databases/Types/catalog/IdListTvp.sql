-- A list of ids (brand ids, attribute value ids, image ids in display order ...). Ordinal keeps the client's order.
CREATE TYPE [catalog].[IdListTvp] AS TABLE
(
    [Id]      BIGINT NOT NULL,
    [Ordinal] INT    NOT NULL,
    PRIMARY KEY ([Id])
);
GO
