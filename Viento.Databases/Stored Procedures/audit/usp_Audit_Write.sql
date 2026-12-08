-- Appends one audit entry. Long values are cut to keep the log small (the API never passes secrets).
CREATE OR ALTER PROCEDURE [audit].[usp_Audit_Write]
    @UserId        BIGINT         = NULL,
    @UserName      NVARCHAR (150) = NULL,
    @Action        VARCHAR (200),
    @EntityType    VARCHAR (60)   = NULL,
    @EntityId      VARCHAR (60)   = NULL,
    @OldValues     NVARCHAR (MAX) = NULL,
    @NewValues     NVARCHAR (MAX) = NULL,
    @StatusCode    SMALLINT       = NULL,
    @CorrelationId VARCHAR (64)   = NULL,
    @IpHash        CHAR (64)      = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [audit].[AuditLog] ([UserId], [UserName], [Action], [EntityType], [EntityId], [OldValues], [NewValues], [StatusCode],
                                    [CorrelationId], [IpHash])
    VALUES (@UserId, LEFT(@UserName, 150), LEFT(@Action, 200), LEFT(@EntityType, 60), LEFT(@EntityId, 60),
            LEFT(@OldValues, 8000), LEFT(@NewValues, 8000), @StatusCode, LEFT(@CorrelationId, 64), @IpHash);
END
GO
