-- Phase 6: drop Type on status lookups. BuildStatus is created in Phase 2.
-- Clean run after restore: 1 → 2 → 3 → 4 → 6.
-- Does not rename ComponentType / MachineType / PackagingType / BuildType.
-- Ids and rows stay; names change. App must ship with this schema.

USE ProcessFlowDB_Test;
GO

EXEC sys.sp_rename N'ProductionStatusType', N'ProductionStatus';
EXEC sys.sp_rename N'ProductionStatus.ProductionStatusTypeId', N'ProductionStatusId', N'COLUMN';
EXEC sys.sp_rename N'ProductionStatusChange.ProductionStatusTypeId', N'ProductionStatusId', N'COLUMN';
EXEC sys.sp_rename N'Barcode.ProductionStatusTypeId', N'ProductionStatusId', N'COLUMN';

EXEC sys.sp_rename N'CartonStatusType', N'CartonStatus';
EXEC sys.sp_rename N'CartonStatus.CartonStatusTypeId', N'CartonStatusId', N'COLUMN';
EXEC sys.sp_rename N'CartonStatusChange.CartonStatusTypeId', N'CartonStatusId', N'COLUMN';
EXEC sys.sp_rename N'FilledCarton.CartonStatusTypeId', N'CartonStatusId', N'COLUMN';
GO

/* Rename leftover PK/FK names that still contain StatusType */
DECLARE @old sysname, @new sysname;

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        o.name,
        REPLACE(REPLACE(o.name, N'ProductionStatusType', N'ProductionStatus'),
                                N'CartonStatusType', N'CartonStatus')
    FROM sys.objects o
    WHERE o.name LIKE N'%StatusType%'
      AND o.type IN (N'PK', N'F', N'UQ', N'D');

OPEN c;
FETCH NEXT FROM c INTO @old, @new;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @old <> @new
        EXEC sys.sp_rename @old, @new, N'OBJECT';
    FETCH NEXT FROM c INTO @old, @new;
END
CLOSE c;
DEALLOCATE c;
GO

SELECT
    t.name AS TableName,
    c.name AS ColumnName
FROM sys.tables t
INNER JOIN sys.columns c ON c.object_id = t.object_id
WHERE c.name LIKE N'%Status%Id'
ORDER BY t.name, c.name;
GO
