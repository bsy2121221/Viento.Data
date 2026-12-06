-- Photos attached to a review (up to 5). Public storage (folder "reviews/u{userId}"), shown on the product page once
-- the review is published. FileKey is the storage key, Url the public URL.
CREATE TABLE [reviews].[ReviewImages]
(
    [Id]          BIGINT         IDENTITY (1, 1) NOT NULL,
    [ReviewId]    BIGINT         NOT NULL,
    [FileKey]     NVARCHAR (400) NOT NULL,
    [Url]         NVARCHAR (500) NOT NULL,
    [ContentType] VARCHAR (50)   NOT NULL,
    [SortOrder]   INT            NOT NULL,
    [CreatedAt]   DATETIME2 (3)  NOT NULL CONSTRAINT [DF_ReviewImages_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_ReviewImages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ReviewImages_Reviews] FOREIGN KEY ([ReviewId]) REFERENCES [reviews].[Reviews] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ReviewImages_Review]
    ON [reviews].[ReviewImages] ([ReviewId] ASC, [SortOrder] ASC);
GO
