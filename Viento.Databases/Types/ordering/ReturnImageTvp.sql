-- Photos attached to a new return request (already saved to private storage by the API).
CREATE TYPE [ordering].[ReturnImageTvp] AS TABLE
(
    [FileKey]     NVARCHAR (400) NOT NULL,
    [ContentType] VARCHAR (50)   NOT NULL,
    [SortOrder]   INT            NOT NULL,
    PRIMARY KEY ([SortOrder])
);
GO
