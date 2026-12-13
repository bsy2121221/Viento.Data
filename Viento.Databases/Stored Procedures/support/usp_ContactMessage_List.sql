-- Admin list of contact-form messages, newest first. @Status NULL = all, 1 = new, 2 = handled.
-- @Search matches name, email, phone and subject. Result sets: 1) page rows, 2) total count, 3) count of new messages.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_List]
    @Status     TINYINT        = NULL,
    @Search     NVARCHAR (100) = NULL,
    @PageNumber INT            = 1,
    @PageSize   INT            = 20
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Like NVARCHAR (102) = CASE WHEN NULLIF(LTRIM(RTRIM(@Search)), N'') IS NULL THEN NULL
        ELSE N'%' + REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(@Search)), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%' END;

    SELECT m.[Id], m.[Name], m.[Email], m.[Phone], m.[Subject], m.[Message], m.[UserId], m.[Status],
           m.[CreatedAt], m.[HandledAt], m.[HandledBy]
    FROM [support].[ContactMessages] m
    WHERE (@Status IS NULL OR m.[Status] = @Status)
      AND (@Like IS NULL OR m.[Name] LIKE @Like OR m.[Email] LIKE @Like OR m.[Phone] LIKE @Like OR m.[Subject] LIKE @Like)
    ORDER BY m.[CreatedAt] DESC, m.[Id] DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;

    SELECT COUNT(*)
    FROM [support].[ContactMessages] m
    WHERE (@Status IS NULL OR m.[Status] = @Status)
      AND (@Like IS NULL OR m.[Name] LIKE @Like OR m.[Email] LIKE @Like OR m.[Phone] LIKE @Like OR m.[Subject] LIKE @Like);

    SELECT COUNT(*) FROM [support].[ContactMessages] WHERE [Status] = 1;
END
GO
