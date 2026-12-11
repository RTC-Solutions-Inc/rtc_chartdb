-- Phase 3: ProductionStatusChange cutover (test DB).
-- Clean run after restore: 1 → 2 → 3 → 4 → 6.
-- Requires Phase 2 (empty ProductionStatusChangeContext).
-- Copies carton payload off the header, then drops ProductionStatusChange.FilledCartonId.
-- Does not dual-write in the app. Assembly ParentBarcodeId is not backfilled (no live source).
-- Restore the Full backup if this goes wrong.

USE ProcessFlowDB_Test;
GO

/* ---------- 3.2 Backfill carton rows ---------- */

INSERT INTO ProductionStatusChangeContext (
    ProductionStatusChangeId,
    FilledCartonId,
    ParentBarcodeId
)
SELECT
    ProductionStatusChangeId,
    FilledCartonId,
    NULL
FROM ProductionStatusChange psc
WHERE psc.FilledCartonId IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM ProductionStatusChangeContext ctx
      WHERE ctx.ProductionStatusChangeId = psc.ProductionStatusChangeId
  );
GO

/* ---------- verify (counts must match) ---------- */

SELECT
    (SELECT COUNT(*)
     FROM ProductionStatusChange
     WHERE FilledCartonId IS NOT NULL) AS HeaderCartonRows,
    (SELECT COUNT(*)
     FROM ProductionStatusChangeContext) AS ContextRows,
    (SELECT COUNT(*)
     FROM ProductionStatusChangeContext
     WHERE FilledCartonId IS NOT NULL) AS ContextCartonRows;

SELECT TOP 20
    psc.ProductionStatusChangeId,
    psc.ProductionStatusTypeId,
    psc.FilledCartonId AS HeaderFilledCartonId,
    ctx.FilledCartonId AS ContextFilledCartonId
FROM ProductionStatusChange psc
INNER JOIN ProductionStatusChangeContext ctx
    ON ctx.ProductionStatusChangeId = psc.ProductionStatusChangeId
WHERE psc.FilledCartonId IS NOT NULL
ORDER BY psc.ProductionStatusChangeId DESC;
GO

/* ---------- 3.5 Drop header FilledCartonId ---------- */

DECLARE @header int =
    (SELECT COUNT(*) FROM ProductionStatusChange WHERE FilledCartonId IS NOT NULL);
DECLARE @ctx int =
    (SELECT COUNT(*) FROM ProductionStatusChangeContext WHERE FilledCartonId IS NOT NULL);

IF @header <> @ctx
BEGIN
    RAISERROR(
        'Phase 3 abort: HeaderCartonRows (%d) <> ContextCartonRows (%d). Column not dropped.',
        16, 1, @header, @ctx);
    RETURN;
END

DECLARE @sql nvarchar(max) = N'';

SELECT @sql = @sql
    + N'ALTER TABLE ProductionStatusChange DROP CONSTRAINT '
    + QUOTENAME(fk.name) + N';'
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc
    ON fkc.constraint_object_id = fk.object_id
INNER JOIN sys.columns c
    ON c.object_id = fkc.parent_object_id
   AND c.column_id = fkc.parent_column_id
WHERE fk.parent_object_id = OBJECT_ID(N'ProductionStatusChange')
  AND c.name = N'FilledCartonId';

SELECT @sql = @sql
    + N'DROP INDEX ' + QUOTENAME(i.name)
    + N' ON ProductionStatusChange;'
FROM sys.indexes i
INNER JOIN sys.index_columns ic
    ON ic.object_id = i.object_id
   AND ic.index_id = i.index_id
INNER JOIN sys.columns c
    ON c.object_id = ic.object_id
   AND c.column_id = ic.column_id
WHERE i.object_id = OBJECT_ID(N'ProductionStatusChange')
  AND i.is_primary_key = 0
  AND i.is_unique_constraint = 0
  AND c.name = N'FilledCartonId';

IF @sql <> N''
    EXEC sys.sp_executesql @sql;

ALTER TABLE ProductionStatusChange DROP COLUMN FilledCartonId;
GO
