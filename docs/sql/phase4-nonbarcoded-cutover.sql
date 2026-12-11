-- Phase 4: keep NonBarcodedInfo, widen PK to bigint, add junction, drop Barcode.NonBarcodedInfoId.
-- Clean run after restore: 1 → 2 → 3 → 4 → 6.
-- Does not create or drop NonBarcodedRow. Does not dual-write in the app.

USE ProcessFlowDB_Test;
GO

/* ---------- orphans: barcodes pointing at a missing info id ---------- */

SELECT
    b.BarcodeId,
    b.NonBarcodedInfoId
FROM Barcode b
WHERE b.NonBarcodedInfoId IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM NonBarcodedInfo n
      WHERE n.NonBarcodedInfoId = b.NonBarcodedInfoId
  );

IF EXISTS (
    SELECT 1
    FROM Barcode b
    WHERE b.NonBarcodedInfoId IS NOT NULL
      AND NOT EXISTS (
          SELECT 1
          FROM NonBarcodedInfo n
          WHERE n.NonBarcodedInfoId = b.NonBarcodedInfoId
      )
)
BEGIN
    RAISERROR(
        'Phase 4 abort: Barcode.NonBarcodedInfoId orphans exist. See the result set.',
        16, 1);
    RETURN;
END
GO

/* ---------- widen NonBarcodedInfoId int → bigint (IDENTITY kept) ---------- */

DECLARE @sql nvarchar(max) = N'';

SELECT @sql = @sql
    + N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(fk.parent_object_id))
    + N' DROP CONSTRAINT ' + QUOTENAME(fk.name) + N';'
FROM sys.foreign_keys fk
WHERE fk.referenced_object_id = OBJECT_ID(N'NonBarcodedInfo');

SELECT @sql = @sql
    + N'ALTER TABLE NonBarcodedInfo DROP CONSTRAINT '
    + QUOTENAME(kc.name) + N';'
FROM sys.key_constraints kc
WHERE kc.parent_object_id = OBJECT_ID(N'NonBarcodedInfo')
  AND kc.type = N'PK';

IF @sql <> N''
    EXEC sys.sp_executesql @sql;

ALTER TABLE NonBarcodedInfo ALTER COLUMN NonBarcodedInfoId bigint NOT NULL;

ALTER TABLE NonBarcodedInfo
    ADD CONSTRAINT PK_NonBarcodedInfo PRIMARY KEY CLUSTERED (NonBarcodedInfoId);
GO

/* ---------- junction, then copy barcode links ---------- */

CREATE TABLE BarcodeNonBarcodedInfo (
    BarcodeId bigint NOT NULL,
    NonBarcodedInfoId bigint NOT NULL,
    CONSTRAINT PK_BarcodeNonBarcodedInfo PRIMARY KEY CLUSTERED (BarcodeId),
    CONSTRAINT FK_BarcodeNonBarcodedInfo_Barcode
        FOREIGN KEY (BarcodeId) REFERENCES Barcode (BarcodeId),
    CONSTRAINT FK_BarcodeNonBarcodedInfo_NonBarcodedInfo
        FOREIGN KEY (NonBarcodedInfoId) REFERENCES NonBarcodedInfo (NonBarcodedInfoId)
);

INSERT INTO BarcodeNonBarcodedInfo (BarcodeId, NonBarcodedInfoId)
SELECT
    b.BarcodeId,
    CAST(b.NonBarcodedInfoId AS bigint)
FROM Barcode b
WHERE b.NonBarcodedInfoId IS NOT NULL;
GO

/* ---------- verify ---------- */

SELECT
    (SELECT COUNT(*) FROM NonBarcodedInfo) AS InfoRows,
    (SELECT COUNT(*) FROM Barcode WHERE NonBarcodedInfoId IS NOT NULL) AS HeaderLinkRows,
    (SELECT COUNT(*) FROM BarcodeNonBarcodedInfo) AS JunctionRows;

SELECT TOP 20
    b.BarcodeId,
    b.NonBarcodedInfoId AS HeaderInfoId,
    j.NonBarcodedInfoId AS JunctionInfoId,
    n.PONumber,
    n.LotNumber,
    n.DateCreated
FROM Barcode b
INNER JOIN BarcodeNonBarcodedInfo j
    ON j.BarcodeId = b.BarcodeId
INNER JOIN NonBarcodedInfo n
    ON n.NonBarcodedInfoId = j.NonBarcodedInfoId
WHERE b.NonBarcodedInfoId IS NOT NULL
ORDER BY b.BarcodeId DESC;
GO

/* ---------- drop Barcode.NonBarcodedInfoId ---------- */

DECLARE @header int = (SELECT COUNT(*) FROM Barcode WHERE NonBarcodedInfoId IS NOT NULL);
DECLARE @junc int = (SELECT COUNT(*) FROM BarcodeNonBarcodedInfo);

IF @header <> @junc
BEGIN
    RAISERROR(
        'Phase 4 abort: HeaderLinkRows (%d) <> JunctionRows (%d). Column not dropped.',
        16, 1, @header, @junc);
    RETURN;
END

DECLARE @sql nvarchar(max) = N'';

SELECT @sql = @sql
    + N'ALTER TABLE Barcode DROP CONSTRAINT '
    + QUOTENAME(fk.name) + N';'
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc
    ON fkc.constraint_object_id = fk.object_id
INNER JOIN sys.columns c
    ON c.object_id = fkc.parent_object_id
   AND c.column_id = fkc.parent_column_id
WHERE fk.parent_object_id = OBJECT_ID(N'Barcode')
  AND c.name = N'NonBarcodedInfoId';

SELECT @sql = @sql
    + N'DROP INDEX ' + QUOTENAME(i.name)
    + N' ON Barcode;'
FROM sys.indexes i
INNER JOIN sys.index_columns ic
    ON ic.object_id = i.object_id
   AND ic.index_id = i.index_id
INNER JOIN sys.columns c
    ON c.object_id = ic.object_id
   AND c.column_id = ic.column_id
WHERE i.object_id = OBJECT_ID(N'Barcode')
  AND i.is_primary_key = 0
  AND i.is_unique_constraint = 0
  AND c.name = N'NonBarcodedInfoId';

IF @sql <> N''
    EXEC sys.sp_executesql @sql;

ALTER TABLE Barcode DROP COLUMN NonBarcodedInfoId;
GO
