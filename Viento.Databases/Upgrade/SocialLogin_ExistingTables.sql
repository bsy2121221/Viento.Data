-- Social / email login: changes to tables created in Phase 1, for an existing database. Safe to run more than once.
-- 1) identity.Users.MobileE164 becomes optional (Google, Facebook and email accounts may have no mobile);
--    the unique constraint is replaced by a filtered unique index so many users can have no mobile.
-- 2) identity.LoginAudit.Method allows 5 = Google and 6 = Facebook.
IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = N'UQ_Users_MobileE164' AND parent_object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    ALTER TABLE [identity].[Users] DROP CONSTRAINT [UQ_Users_MobileE164];
    PRINT N'Dropped constraint UQ_Users_MobileE164';
END
GO

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'[identity].[Users]') AND name = N'MobileE164' AND is_nullable = 0)
BEGIN
    ALTER TABLE [identity].[Users] ALTER COLUMN [MobileE164] VARCHAR (16) NULL;
    PRINT N'identity.Users.MobileE164 is now nullable';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Users_MobileE164' AND object_id = OBJECT_ID(N'[identity].[Users]'))
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Users_MobileE164]
        ON [identity].[Users] ([MobileE164] ASC)
        WHERE ([MobileE164] IS NOT NULL);
    PRINT N'Created index UX_Users_MobileE164';
END
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_LoginAudit_Method'
           AND parent_object_id = OBJECT_ID(N'[identity].[LoginAudit]') AND definition NOT LIKE N'%6%')
BEGIN
    ALTER TABLE [identity].[LoginAudit] DROP CONSTRAINT [CK_LoginAudit_Method];
    ALTER TABLE [identity].[LoginAudit] ADD CONSTRAINT [CK_LoginAudit_Method] CHECK ([Method] BETWEEN 1 AND 6);
    PRINT N'CK_LoginAudit_Method now allows Google (5) and Facebook (6)';
END
GO
