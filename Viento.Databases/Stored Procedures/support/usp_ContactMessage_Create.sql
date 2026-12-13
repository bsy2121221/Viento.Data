-- A message from the storefront "Contact us" form. Returns the new Id. The API also queues the admin alert
-- (email to the admin inbox + the admins' bell) in the same transaction.
CREATE OR ALTER PROCEDURE [support].[usp_ContactMessage_Create]
    @Name    NVARCHAR (150),
    @Email   NVARCHAR (256),
    @Phone   VARCHAR (20)    = NULL,
    @Subject NVARCHAR (200),
    @Message NVARCHAR (4000),
    @UserId  BIGINT          = NULL,
    @IpHash  CHAR (64)       = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [support].[ContactMessages] ([Name], [Email], [Phone], [Subject], [Message], [UserId], [IpHash])
    VALUES (@Name, @Email, @Phone, @Subject, @Message, @UserId, @IpHash);

    SELECT CAST(SCOPE_IDENTITY() AS BIGINT);
END
GO
