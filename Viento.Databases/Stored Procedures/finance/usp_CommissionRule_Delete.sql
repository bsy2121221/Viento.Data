-- Deletes a commission rule. Posted seller orders keep their stored commission. To stop a rule from a date while
-- keeping its history, set EffectiveTo instead.
CREATE OR ALTER PROCEDURE [finance].[usp_CommissionRule_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM [finance].[CommissionRules] WHERE [Id] = @Id;
    IF @@ROWCOUNT = 0
        THROW 62404, N'Finance.RuleNotFound|Commission rule not found.', 1;
END
GO
