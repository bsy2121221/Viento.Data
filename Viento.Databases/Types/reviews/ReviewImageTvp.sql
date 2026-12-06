-- Photos of a review being saved (already stored in public storage by the API). Replaces the review's photo list.
CREATE TYPE [reviews].[ReviewImageTvp] AS TABLE
(
    [FileKey]     NVARCHAR (400) NOT NULL,
    [Url]         NVARCHAR (500) NOT NULL,
    [ContentType] VARCHAR (50)   NOT NULL,
    [SortOrder]   INT            NOT NULL,
    PRIMARY KEY ([SortOrder])
);
GO
