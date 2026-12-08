-- Seed (Phase 7): the default commission rule, 10% with no fixed fee, from 1 Nov 2026. PLACEHOLDER: replace it with the
-- commission agreed by the business (Admin > Finance > Commission rules), and add category or seller rules as needed.
-- Inserted only when no default rule exists, so admin changes are kept.
IF NOT EXISTS (SELECT 1 FROM [finance].[CommissionRules] WHERE [Scope] = 1)
BEGIN
    INSERT INTO [finance].[CommissionRules] ([Scope], [Percent], [FixedFee], [EffectiveFrom], [Note])
    VALUES (1, 10.00, 0, '2026-11-01', N'Default commission (placeholder - replace with the agreed rate)');
    PRINT N'Seeded the default commission rule (10%)';
END
GO
