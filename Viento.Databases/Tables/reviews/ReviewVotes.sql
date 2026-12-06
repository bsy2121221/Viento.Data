-- (link) "Helpful" votes: one per signed-in user per review (not on their own review). Reviews.HelpfulCount is kept
-- in step by reviews.usp_ReviewVote_Set.
CREATE TABLE [reviews].[ReviewVotes]
(
    [ReviewId]  BIGINT        NOT NULL,
    [UserId]    BIGINT        NOT NULL,
    [CreatedAt] DATETIME2 (3) NOT NULL CONSTRAINT [DF_ReviewVotes_CreatedAt] DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT [PK_ReviewVotes] PRIMARY KEY CLUSTERED ([ReviewId] ASC, [UserId] ASC),
    CONSTRAINT [FK_ReviewVotes_Reviews] FOREIGN KEY ([ReviewId]) REFERENCES [reviews].[Reviews] ([Id]),
    CONSTRAINT [FK_ReviewVotes_Users] FOREIGN KEY ([UserId]) REFERENCES [identity].[Users] ([Id])
);
GO
