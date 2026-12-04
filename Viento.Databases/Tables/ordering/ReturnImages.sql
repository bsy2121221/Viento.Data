-- Photos the buyer attached to a return request (private storage; served through authorised endpoints only).
CREATE TABLE [ordering].[ReturnImages]
(
    [Id]              BIGINT         IDENTITY (1, 1) NOT NULL,
    [ReturnRequestId] BIGINT         NOT NULL,
    [FileKey]         NVARCHAR (400) NOT NULL,
    [ContentType]     VARCHAR (50)   NOT NULL,
    [SortOrder]       INT            NOT NULL,
    CONSTRAINT [PK_ReturnImages] PRIMARY KEY CLUSTERED ([Id] ASC),
    CONSTRAINT [FK_ReturnImages_ReturnRequests] FOREIGN KEY ([ReturnRequestId]) REFERENCES [ordering].[ReturnRequests] ([Id])
);
GO

CREATE NONCLUSTERED INDEX [IX_ReturnImages_Return]
    ON [ordering].[ReturnImages] ([ReturnRequestId] ASC);
GO
