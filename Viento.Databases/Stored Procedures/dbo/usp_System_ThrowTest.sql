-- Development helper: raises the given business error so the THROW → ProblemDetails mapping can be tested.
-- Called by POST /api/v1/dev/sql-error (Development only).
CREATE OR ALTER PROCEDURE [dbo].[usp_System_ThrowTest]
    @ErrorNumber INT,
    @Message     NVARCHAR (2048)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ErrorNumber NOT BETWEEN 50000 AND 99999
        THROW 50400, N'Common.InvalidErrorNumber|Error number must be between 50000 and 99999.', 1;

    THROW @ErrorNumber, @Message, 1;
END
GO
