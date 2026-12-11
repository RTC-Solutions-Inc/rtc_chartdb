# RTC database implementation plan

Living document. Edit this file as we find issues. Chat is for decisions and questions, not the source of truth.

**Diagram snapshot:** ChartDB export `ChartDB(RTC Main App Database (sql_server)).json` dated 2026-12-09 14:24 UTC. The live ChartDB diagram is ahead of that file for several locked items below (Property names, Manufacturer.Name, PackagingProperty PK, TimeFinished nullability, Unit → MachineTypeProperty). Treat this document as the CREATE-script source until a new export is dropped in.

**How to use this file**

- Check boxes as we lock a decision or finish a step.
- Add notes under the relevant phase rather than rewriting history in chat.
- If the diagram and this file disagree, call it out here and pick one.

### Clean run after restore (test DB)

Restore the Full backup, then run these once, in order, in SSMS (`USE ProcessFlowDB_Test` is already in each file):

1. [`docs/sql/phase1-component-tables.sql`](sql/phase1-component-tables.sql) — `DataType` → `UnitType` → `Unit`. `ComponentTypeProperty` uses `UnitType`; `ManufacturerPartProperty` uses `Unit`.
2. [`docs/sql/phase2-remaining-tables.sql`](sql/phase2-remaining-tables.sql) — includes `BuildStatus` seed (1–4) / `BuildStatusChange`; no `NonBarcodedRow`.
3. [`docs/sql/phase3-status-change-cutover.sql`](sql/phase3-status-change-cutover.sql)
4. [`docs/sql/phase4-nonbarcoded-cutover.sql`](sql/phase4-nonbarcoded-cutover.sql) — alter `NonBarcodedInfo` in place; create junction
5. [`docs/sql/phase6-status-rename.sql`](sql/phase6-status-rename.sql) — drop `Type` on production/carton status lookups

Phase 5 (unused drops) is still ignored. Property views/triggers are later.

---

## Handoff to the app agent

This file is the schema rollout plan for the **RTC main app** database (SQL Server / T-SQL in SSMS). It was written from the ChartDB diagram plus locked decisions. This ChartDB repo does **not** contain the app, mockups, or production data.

**Mock check done 2026-12-09** (app agent with mockups). Locked results are in Locked decisions. Open mock gaps stay in Still open — do not silently lock them.

### What the mock check assumed (for later wiring)

| Area | Plan |
| --- | --- |
| Naming | **Property**, not Attribute. Packaging mock still says Attribute in types/labels — rename when wiring, not a second definition family. |
| Component vs manufacturer part | Values on `ManufacturerPartProperty`. View grain is manufacturer part. |
| Type → fields | App-only from `*TypeProperty` tables. |
| Datatypes | Seed **String, Int, Decimal**. No user-defined types. Int vs Decimal is app validation; SQL `ValueDecimal` is always `decimal(18,3)`. Pivot: Int and Decimal → decimal columns; String → varchar. |
| Widths | Keep ChartDB widths. Do not widen to the mock’s 75. |
| Receive / lots | `ManufacturerPartLot` is receive. No `ReceiveReel` table. |
| Machines | Same definitional pattern as component/packaging. Mock slots with `MachineId = 1` and no Machine row convert onto a real `Machine`. |
| Notes | Only where a screen needs them. Mock uses Notes on `DataType` and `Build` only. |
| Purchase quotes | Mock-only (`PurchaseRuleset`, `PurchaseRule`, `PurchaseQuoteQuery`). Out of this schema unless we add a purchase area later. |
| Non-barcoded | Keep `NonBarcodedInfo`, widen PK to bigint in Phase 4, move `Barcode.NonBarcodedInfoId` onto `BarcodeNonBarcodedInfo`. No `NonBarcodedRow`. |

### What Phase 1 actually creates

Empty Component-family tables only (`DataType` through `ManufacturerPartProperty`, including `UnitType`). No production ALTER. No app writes required yet.

### How to report back

Add a short section (or comment under Still open) listing: mockup/screen, consistent or not, suggested schema change if any. Leave locked tables as-is unless the mismatch is real.

---

## Status of this plan

| Item | Status |
| --- | --- |
| Phase 1 — create Component tables | Re-run after restore |
| Phase 2 — remaining new tables (incl. Build status; no NonBarcodedRow) | Re-run after restore |
| Phase 3 — ProductionStatusChange cutover | Re-run after restore |
| Phase 4 — NonBarcodedInfo bigint + junction | Re-run after restore |
| Phase 5 — drop unused tables | Later / ignore for now |
| Phase 6 — drop Status `Type` | Re-run after restore (Build status is in Phase 2) |

---

## Working rules

1. **Create-only first.** New green tables go in empty, including `ProductionStatusChangeContext`. Non-barcoded: keep live `NonBarcodedInfo` and widen it in Phase 4. Data moves only in the cutover phases (3 and 4).
2. **Do not drop or rename live columns until backfill is verified.** Especially `ProductionStatusChange.FilledCartonId` and `Barcode.NonBarcodedInfoId`.
3. **Header vs payload.** Status, user, and time stay on `ProductionStatusChange`. Anything that is only meaningful for one status lives on `ProductionStatusChangeContext`.
4. **No extra discriminator.** `ProductionStatusTypeId` already says whether a carton or parent barcode belongs. Do not add a kind/enum column on the context table.
5. **Real foreign keys.** `ParentBarcodeId` points at `Barcode.BarcodeId`, not at `AssemblyBarcode`.
6. **IDENTITY on surrogate PKs.** ChartDB cannot draw auto-increment. In T-SQL, every single-column table PK (`ComponentId`, `UnitId`, …) is `bigint IDENTITY`. Composite PKs on join tables are not identity.
7. **Property, not Attribute.** Component, machine, and packaging families use Property in table and column names (`PropertyDefinition`, `ComponentTypeProperty`, …).
8. **T-SQL in SSMS.** Target is SQL Server. Table/view/index scripts are T-SQL run in SSMS (or equivalent), schema `dbo`. The “intended shapes” in this doc are sketches, not paste-ready batches. Real scripts use `CREATE TABLE dbo.…`, `IDENTITY(1,1)`, named `CONSTRAINT`s, and `AS ( … ) PERSISTED` for computed columns. Not MySQL `AUTO_INCREMENT`, not Postgres `SERIAL` / `GENERATED ALWAYS`.

---

## Diagram legend (as of this snapshot)

| Color | Meaning | Count in snapshot |
| --- | --- | --- |
| Green `#4ade80` | New, not in DB | Most of Component, machines, packaging, builds, context table |
| Slightly different green `#4dee8a` | Treat as new | `BillOfMaterials`, `BillOfMaterialsLineItem`, `ProductBuildType` |
| Orange `#fb923c` | Modified from DB | `ProductionStatusChange` only |
| Cyan `#22d3ee` | In DB as-is | Existing app tables |
| Red `#f43f5e` | Unused / to be removed | `ShipmentStatusChangeOld`, `UnitOfMeasure` |

---

## Locked decisions

| Topic | Decision |
| --- | --- |
| `Manufacturer.Name` | `varchar(50)` |
| IDENTITY | Every surrogate (single-column) PK is `IDENTITY`. Diagram omission is ChartDB, not the schema. |
| Manufacturer part property table | `ManufacturerPartProperty` (typo gone) |
| Attribute → Property | Rename across component, machine, and packaging. Shared lookup is `PropertyDefinition`. Packaging mock still says Attribute in UI — convert when wiring. |
| User-defined datatypes | No. Seed **three** `DataType` rows: `String`, `Int`, `Decimal`. |
| Int vs Decimal | App validation only. SQL still stores `Value varchar(100)` and computes `ValueDecimal decimal(18,3)` for both. |
| Pivoted view column types | `UnitType.DataTypeId` (via `Unit.UnitTypeId`): Int and Decimal → decimal columns from `ValueDecimal`; String → varchar from `Value`. Do not infer type from `ValueDecimal IS NULL`. |
| Unit vs UnitType | `DataType` lives on `UnitType`, not on `Unit`. `Unit.UnitTypeId` → `UnitType`. ChartDB column on `UnitType` is drawn as `DataType`; SQL name is `DataTypeId`. |
| Component type ↔ units | Type-property picks the **family** (`ComponentTypeProperty.UnitTypeId`). The stored value picks the **unit** (`ManufacturerPartProperty.UnitId`). App should require that unit’s `UnitTypeId` to match. Packaging/machine type-properties still use `UnitId` (diagram). |
| Column widths | Keep ChartDB / this plan (`RTCPartNumber varchar(6)`, MPN `varchar(50)`, `Value varchar(100)`, names `varchar(50)`). Do not widen to the mock’s 75. |
| `ManufacturerPart.IsActive` | `bit NOT NULL` default `1`. Inactive parts stay on the component; drop out of quotes and receive. Not on ChartDB 12.8 — add it. |
| Receive / lots | One table: `ManufacturerPartLot`. No separate `ReceiveReel`. |
| Machines | `MachineType` → `MachineTypeProperty` → `Machine` → `MachineProperty` → `MachineSlot`. Convert mock slots onto a real machine. `MachineSlotNumber varchar(10)`. |
| Notes | Do not add extra Notes on Name-only tables. Mock only needs Notes on `DataType` (seed display) and `Build` (already on ChartDB). |
| Purchase quotes | Out of this schema (`PurchaseRuleset`, `PurchaseRule`, `PurchaseQuoteQuery`) unless we add a purchase area later. |
| `PackagingProperty` PK | Composite `(PackagingId, PropertyDefinitionId)` |
| `Unit` → `MachineTypeProperty.UnitId` | Relationship exists |
| `BarcodeBuild.TimeFinished` | `NULL` until the board finishes |
| `UnitOfMeasure` (unused group) | Ignore. May or may not even be in the DB. Separate leftover. Deal with later. |
| `PropertyDefinition.Name` | `UNIQUE`. The view uses Name as the column alias, so two definitions with the same name would fail `CREATE VIEW`. A different property is a different `PropertyDefinitionId` **and** a different Name. |
| Non-barcoded table | Keep `NonBarcodedInfo`. Widen `NonBarcodedInfoId` to `bigint` in place. No `NonBarcodedRow`. |
| Status lookup names | Drop `Type`. Lookup is `XStatus`, history is `XStatusChange`, current column is `XStatusId`. `ShipmentStatus` already matches. |
| App vs schema | Schema changes go to the test DB first. Production cutover is downtime: ship the matching app build with the schema, then bring the app back. |

### Property table names

| Old (diagram snapshot / test DB) | Locked name |
| --- | --- |
| AttributeDefinition | PropertyDefinition |
| ComponentTypeAttribute | ComponentTypeProperty |
| ManufacturerPartAttribute / ManufactuererPartAttribute | ManufacturerPartProperty |
| PackagingTypeAttribute | PackagingTypeProperty |
| PackagingAttribute | PackagingProperty |
| MachineTypeAttribute | MachineTypeProperty |
| MachineAttribute | MachineProperty |

FKs that were `AttributeDefinitionId` become `PropertyDefinitionId`.

---

## Still open

Do not silently lock these.

- [ ] **`ManufacturerPartLot.PONumber`.** ChartDB `NOT NULL`; mock optional.
  - Decision:
- [ ] **`BillOfMaterialsLineItem.SortIndex`.** Mock drag-reorder only; not on ChartDB.
  - Decision:
- [x] **`Build.Status` / `CompletedEarly`.** Use `BuildStatus` + `BuildStatusChange` + `Build.BuildStatusId`. Seed starts at **1** (not 0): 1 Created, 2 PushedToProduction, 3 Processing, 4 Completed. `Build.BuildStatusId` default 1. `CompletedEarly` is likely a status value (or change payload), not a separate column, unless the mock treats it as independent of status.
  - Decision: locked 2026-12-10 — naming + seed ids; CompletedEarly still confirm vs mock
- [ ] **`CompletedEarly`.** Status value vs extra column vs change payload.
  - Decision:
- [ ] **Per-family property views.** RyanTestDB trigger already keeps a manufacturer-part view separate from packaging/machine. Same pattern later. Remaining: `CREATE OR ALTER VIEW` on every type-property change; grain is manufacturer part.
  - Decision:
- [x] **Final non-barcoded table name.** Keep `NonBarcodedInfo`. Widen `NonBarcodedInfoId` int → bigint in place. Do not create `NonBarcodedRow` / rename. Phase 2 empty stand-ins are dropped in Phase 4.
  - Decision: locked 2026-12-10

---

## Phase 1 — Create Component tables

Empty tables only. No app writes required yet. No existing production rows to migrate.

SSMS script: [`docs/sql/phase1-component-tables.sql`](sql/phase1-component-tables.sql). Replace `<db>` in the `USE` line.

### Create order (FK-safe)

1. `DataType`
2. `PropertyDefinition`
3. `UnitType` (FK `DataType`)
4. `Unit` (FK `UnitType`)
5. `ComponentType`
6. `ComponentTypeProperty` (composite PK, FKs to type / definition / UnitType)
7. `Component`
8. `Manufacturer`
9. `ManufacturerPart`
10. `ManufacturerPartProperty` (composite PK, FK to Unit)

### Intended shapes

Sketch only. When we write the SSMS script it looks like this (same for the rest):

```sql
CREATE TABLE dbo.DataType (
    DataTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(25) NOT NULL,
    Notes varchar(250) NULL,
    CONSTRAINT PK_DataType PRIMARY KEY CLUSTERED (DataTypeId)
);
```

```text
DataType (
    DataTypeId bigint IDENTITY PK,
    Name varchar(25) NOT NULL,
    Notes varchar(250) NULL
)

PropertyDefinition (
    PropertyDefinitionId bigint IDENTITY PK,
    Name varchar(50) NOT NULL UNIQUE   -- view column alias; different property = different name
)

UnitType (
    UnitTypeId bigint IDENTITY PK,
    Name varchar(50) NOT NULL,
    Description varchar(300) NULL,
    DataTypeId bigint NOT NULL FK → DataType
)

Unit (
    UnitId bigint IDENTITY PK,
    Name varchar(50) NOT NULL,
    Description varchar(200) NULL,
    Abbreviation varchar(5) NOT NULL,   -- empty-abbrev row = “no unit”
    UnitTypeId bigint NOT NULL FK → UnitType
)

ComponentType (
    ComponentTypeId bigint IDENTITY PK,
    Name varchar(50) NOT NULL,
    Description varchar(200) NULL
)

ComponentTypeProperty (
    ComponentTypeId bigint NOT NULL FK → ComponentType,
    PropertyDefinitionId bigint NOT NULL FK → PropertyDefinition,
    UnitTypeId bigint NOT NULL FK → UnitType,
    IsRequired bit NOT NULL,
    PRIMARY KEY (ComponentTypeId, PropertyDefinitionId)
)

Component (
    ComponentId bigint IDENTITY PK,
    RTCPartNumber varchar(6) NOT NULL,
    Description varchar(250) NULL,
    ComponentTypeId bigint NOT NULL FK → ComponentType
)

Manufacturer (
    ManufacturerId bigint IDENTITY PK,
    Name varchar(50) NOT NULL
)

ManufacturerPart (
    ManufacturerPartId bigint IDENTITY PK,
    ComponentId bigint NOT NULL FK → Component,
    ManufacturerId bigint NOT NULL FK → Manufacturer,   -- one-to-many
    ManufacturerPartNumber varchar(50) NOT NULL,
    Priority int NOT NULL,
    IsActive bit NOT NULL DEFAULT 1   -- not on ChartDB 12.8; add it
)

ManufacturerPartProperty (
    ManufacturerPartId bigint NOT NULL FK → ManufacturerPart,
    PropertyDefinitionId bigint NOT NULL FK → PropertyDefinition,
    Value varchar(100) NOT NULL,
    ValueDecimal AS (TRY_CONVERT(decimal(18,3), Value)) PERSISTED,  -- nullable; failed convert = NULL
    UnitId bigint NOT NULL FK → Unit,
    PRIMARY KEY (ManufacturerPartId, PropertyDefinitionId)
)
```

Same `Value` / `ValueDecimal` pattern on `PackagingProperty` and `MachineProperty` in Phase 2.

### Seed data (optional, same script or follow-up)

- [ ] Three `DataType` rows: `String`, `Int`, `Decimal`
- [ ] A “no unit” `UnitType` row pointed at String, plus a `Unit` row (abbreviation empty) pointed at that type
- [ ] Any starting `ComponentType` list

### Phase 1 done when

- [ ] All ten tables exist in the target database
- [ ] FKs and composite PKs match the locked names above
- [ ] Surrogate PKs are IDENTITY
- [ ] No existing tables were altered

---

## Phase 2 — Create remaining new tables

Still create-only. Order is by dependency, not by canvas area.

SSMS script: [`docs/sql/phase2-remaining-tables.sql`](sql/phase2-remaining-tables.sql). Same `USE ProcessFlowDB_Test` as Phase 1. Empty tables only — no backfill, no column drops.

### 2a. Packaging (needed later for lots)

1. `PackagingType`
2. `PackagingTypeProperty`
3. `Packaging`
4. `PackagingProperty` — PK `(PackagingId, PropertyDefinitionId)`

Same `Value` / `ValueDecimal` pattern as `ManufacturerPartProperty`. Packaging mock labels may still say Attribute until wiring.

### 2b. Machines

1. `MachineType`
2. `MachineTypeProperty` (`UnitId` FK → `Unit`)
3. `Machine`
4. `MachineProperty`
5. `MachineSlot` — `MachineSlotNumber varchar(10)`, `SlotBarcodeNumber varchar(10)`

Mock slots that used `MachineId = 1` with no Machine row convert onto a real `Machine` row.

### 2c. BOM (touches existing `Product`)

1. `BuildType`
2. `ProductBuildType` (`ProductId` → existing `Product`)
3. `BillOfMaterials`
4. `BillOfMaterialsLineItem` (needs `Component`)
5. `BillOfMaterialsLineItemSlot` (needs `MachineSlot`)

```text
ProductBuildType (
    ProductBuildTypeId bigint IDENTITY PK,
    ProductId int NOT NULL FK → Product,   -- existing
    BuildTypeId bigint NOT NULL FK → BuildType,
    Active bit NOT NULL
)

BillOfMaterials (
    BillOfMaterialsId bigint IDENTITY PK,
    Name varchar(50) NOT NULL,
    ProductBuildTypeId bigint NOT NULL FK → ProductBuildType,
    CreatedDate datetime NOT NULL DEFAULT GETDATE(),
    RevisionNumber int NOT NULL
)

BillOfMaterialsLineItem (
    BillOfMaterialsLineItemId bigint IDENTITY PK,
    BillOfMaterialsId bigint NOT NULL FK → BillOfMaterials,
    Quantity bigint NOT NULL,              -- ChartDB bigint; mock used decimal — keep bigint
    ComponentId bigint NOT NULL FK → Component
    -- SortIndex: mock drag-reorder only; not on ChartDB — still open
)

BillOfMaterialsLineItemSlot (
    BillOfMaterialsLineItemSlotId bigint IDENTITY PK,   -- keep surrogate PK
    BillOfMaterialsLineItemId bigint NOT NULL FK → BillOfMaterialsLineItem,
    MachineSlotId bigint NOT NULL FK → MachineSlot
)
```

### 2d. Builds and lot tracking (no production writes yet)

1. `BuildStatus` (lookup; no `Type`)
2. `ManufacturerPartLot` — this **is** receive; no `ReceiveReel`
3. `Build` (includes `BuildStatusId`)
4. `BuildStatusChange`
5. `BarcodeBuild` (`BarcodeId` → existing `Barcode`; `TimeFinished` nullable)
6. `MachineSlotLotChange`

```text
ManufacturerPartLot (
    ManufacturerPartLotId bigint IDENTITY PK,
    LotCode varchar(50) NOT NULL,
    ManufacturerPartId bigint NOT NULL FK → ManufacturerPart,
    ReceivedDate smalldatetime NOT NULL,
    Quantity int NOT NULL,
    PackagingId bigint NOT NULL FK → Packaging,
    PONumber varchar(50) NOT NULL          -- ChartDB NOT NULL; mock optional — still open
)

Build (
    BuildId bigint IDENTITY PK,
    BillOfMaterialsId bigint NOT NULL FK → BillOfMaterials,
    CreatedDate datetime NOT NULL DEFAULT GETDATE(),
    BuildNumber varchar(20) NOT NULL,
    BuildDate datetime NOT NULL,           -- scheduled; no default
    Notes varchar(500) NULL,               -- mock uses this
    ExpectedQuantity int NOT NULL,
    BuildTypeId bigint NOT NULL FK → BuildType,
    BuildStatusId int NOT NULL DEFAULT 1 FK → BuildStatus,  -- 1 Created
    LastModified datetime NOT NULL DEFAULT GETDATE()  -- INSERT only; app still stamps updates
)

BarcodeBuild (
    BarcodeBuildId bigint IDENTITY PK,
    BarcodeId bigint NOT NULL FK → Barcode,
    BuildId bigint NOT NULL FK → Build,
    TimeStarted datetime NOT NULL DEFAULT GETDATE(),
    TimeFinished datetime NULL             -- completed later; no default
)
```

`MachineSlotLotChange` usage is documented on the diagram; copy is in the appendix. Do not implement the pick-and-place writes until the app is ready. Creating the table is enough here.

### 2e. Status-change payload table (create empty, do not cut over)

Create `ProductionStatusChangeContext` in this phase or at the start of Phase 3. Creating it empty is safe; **do not drop `ProductionStatusChange.FilledCartonId` yet.**

```text
ProductionStatusChangeContext (
    ProductionStatusChangeId bigint NOT NULL PK
        FK → ProductionStatusChange,
    FilledCartonId bigint NULL FK → FilledCarton,
    ParentBarcodeId bigint NULL FK → Barcode.BarcodeId
)
```

SQL we want on this table (not shown as columns on the diagram):

```sql
CONSTRAINT CK_ProductionStatusChangeContext_OneTarget CHECK (
    (CASE WHEN FilledCartonId IS NOT NULL THEN 1 ELSE 0 END
   + CASE WHEN ParentBarcodeId IS NOT NULL THEN 1 ELSE 0 END) = 1
);

CREATE INDEX IX_PSCContext_FilledCartonId
    ON dbo.ProductionStatusChangeContext (FilledCartonId)
    WHERE FilledCartonId IS NOT NULL;

CREATE INDEX IX_PSCContext_ParentBarcodeId
    ON dbo.ProductionStatusChangeContext (ParentBarcodeId)
    WHERE ParentBarcodeId IS NOT NULL;
```

Exactly one payload column filled when a context row exists. Status → which column is still the existing type-3 (in carton) check, plus the same for in-assembly. No kind column.

### 2f. Non-barcoded — not in Phase 2

Do not create `NonBarcodedRow`. Phase 4 widens live `NonBarcodedInfo` and creates `BarcodeNonBarcodedInfo`.

---

## Phase 3 — ProductionStatusChange cutover (data-preserving)

SSMS script (test DB, backfill then drop): [`docs/sql/phase3-status-change-cutover.sql`](sql/phase3-status-change-cutover.sql).

**Why this is separate:** ChartDB still shows `FilledCartonId` on the header (orange / modified). We cannot drop it in the same step as creating the context table.

**App note (not a schema lock):** Live RTC-Workflow EF on `applet-ui-restyle` does **not** map `ProductionStatusChange.FilledCartonId`. Current carton is `Barcode.FilledCartonId`. **Confirm live SQL** before dual-write or drop — the column may already be unused on the header in production even if ChartDB still draws it.

**Target**

- Header: `ProductionStatusChangeId`, `BarcodeId`, `ProductionStatusTypeId`, `TimeOfChange`, `UserId`
- Optional 1:1 row on `ProductionStatusChangeContext` only when that status has extra context
- In carton → `FilledCartonId`
- In assembly → `ParentBarcodeId` (snapshot of `AssemblyBarcode.ParentId` at write time)
- Everything else → no context row

### Step 3.1 — Create context table

- [ ] Table + CHECK + FKs + filtered indexes exist
- [ ] Header still has `FilledCartonId`

### Step 3.2 — Backfill existing carton history

Copy every header row that already has a carton:

```sql
INSERT INTO dbo.ProductionStatusChangeContext
    (ProductionStatusChangeId, FilledCartonId, ParentBarcodeId)
SELECT
    ProductionStatusChangeId,
    FilledCartonId,
    NULL
FROM dbo.ProductionStatusChange
WHERE FilledCartonId IS NOT NULL
  AND ProductionStatusChangeId NOT IN (
      SELECT ProductionStatusChangeId FROM dbo.ProductionStatusChangeContext
  );
```

- [ ] Count of context rows = count of header rows with `FilledCartonId IS NOT NULL`
- [ ] Spot-check type-3 rows

### Step 3.3 — Dual-write in the app

Writes for “in carton” insert/update **both** the header column and the context row. Reads can still use the header.

- [ ] Carton status change writes context
- [ ] Assembly status change writes context (`ParentBarcodeId` from `AssemblyBarcode.ParentId`, FK to `Barcode`)
- [ ] Other statuses still write header only

### Step 3.4 — Switch reads

- [ ] Any query that used `ProductionStatusChange.FilledCartonId` joins to context instead
- [ ] Reports / history screens verified against a known carton and a known assembly

### Step 3.5 — Stop writing the header column, then drop it

Only after 3.4 is proven:

- [ ] App no longer writes `ProductionStatusChange.FilledCartonId`
- [ ] Recheck backfill counts (no new header-only carton rows)
- [ ] `ALTER TABLE dbo.ProductionStatusChange DROP COLUMN FilledCartonId;`
- [ ] Mark `ProductionStatusChange` cyan (in DB as-is) on the diagram

### Rollback for Phase 3

Until 3.5, rollback is “stop using the context table.” Header still has the carton column. After 3.5, restoring the column would require copying context carton ids back — keep the backfill script inverted until we are comfortable.

---

## Phase 4 — NonBarcodedInfo in place (data-preserving)

SSMS script: [`docs/sql/phase4-nonbarcoded-cutover.sql`](sql/phase4-nonbarcoded-cutover.sql).

Keep the live table and name. Widen `NonBarcodedInfoId` `int` → `bigint` (IDENTITY stays). Create `BarcodeNonBarcodedInfo` pointing at `NonBarcodedInfo`, copy barcode links, drop `Barcode.NonBarcodedInfoId`. Rows never leave `NonBarcodedInfo`. No `NonBarcodedRow`.

**Live today**

```text
NonBarcodedInfo (NonBarcodedInfoId int IDENTITY PK, PONumber, LotNumber, DateCreated)
Barcode.NonBarcodedInfoId int NULL FK → NonBarcodedInfo
```

**Target**

```text
NonBarcodedInfo (NonBarcodedInfoId bigint IDENTITY PK, same payload)
BarcodeNonBarcodedInfo (BarcodeId PK → Barcode, NonBarcodedInfoId → NonBarcodedInfo)
Barcode no longer has NonBarcodedInfoId
```

Shared PO/lot rows stay shared. `id` 5 stays 5; it is the same column, only wider.

### Steps (in the script)

1. Abort if barcode orphans exist.
2. Drop FKs/PK, `ALTER COLUMN NonBarcodedInfoId bigint`, recreate PK.
3. Create junction, copy `Barcode.NonBarcodedInfoId`.
4. Verify counts, then drop `Barcode.NonBarcodedInfoId`.

App dual-write / read switch is later, same as Phase 3.

### Rollback for Phase 4

Until the barcode column is dropped, rollback is restore from backup (or re-add the FK). After the drop, restore the Full backup.

---

## Phase 5 — Removals (later)

- [ ] `ShipmentStatusChangeOld` — unused; drop when nothing still references it
- [ ] `UnitOfMeasure` — **ignore for now.** Separate leftover, may not even exist in production. Not part of this rollout.

---

## Phase 6 — Drop `Type` on status lookups

SSMS script: [`docs/sql/phase6-status-rename.sql`](sql/phase6-status-rename.sql).

`BuildStatus` / `BuildStatusChange` are created in **Phase 2**, not here. This phase only renames live production/carton lookups.

Test DB first. Production is a downtime window: apply schema, deploy the app that uses the new names, then bring users back. Do not rename `ComponentType` / `MachineType` / `PackagingType` / `BuildType` — those are kinds of entities, not status lookups. Leave item-testing `Status` and `InventoryCountSessionStatus` alone.

Keep the three (then four) status+change pairs **separate**. Same pattern, different subjects. On ChartDB, put each pair next to the entity it describes, not in one history pile.

### Rename map (in place, `sp_rename`)

| Current | New |
| --- | --- |
| `ProductionStatusType` | `ProductionStatus` |
| `ProductionStatusTypeId` (lookup PK, `ProductionStatusChange`, `Barcode`) | `ProductionStatusId` |
| `CartonStatusType` | `CartonStatus` |
| `CartonStatusTypeId` (lookup PK, `CartonStatusChange`, `FilledCarton`) | `CartonStatusId` |
| `ShipmentStatus` / `ShipmentStatusId` | Already correct — no rename |

Also rename PK/FK constraint names so they match (e.g. `FK_ProductionStatusType_ProductionStatusChange` → `FK_ProductionStatus_ProductionStatusChange`).

`ProductionStatusChange`, `CartonStatusChange`, `ShipmentStatusChange` table names stay. Only the lookup and the `…TypeId` columns change.

### New Build pair (created in Phase 2, not renamed here)

```text
BuildStatus (
    BuildStatusId int IDENTITY PK,
    Name varchar(50) NOT NULL,
    Description varchar(300) NULL
)

BuildStatusChange (
    BuildStatusChangeId bigint IDENTITY PK,
    BuildId bigint NOT NULL FK → Build,
    BuildStatusId int NOT NULL FK → BuildStatus,
    TimeOfChange datetime NOT NULL DEFAULT GETDATE(),
    UserId int NOT NULL FK → User
)

Build.BuildStatusId int NOT NULL DEFAULT 1 FK → BuildStatus   -- current status; on CREATE TABLE in Phase 2
Build.LastModified datetime NOT NULL DEFAULT GETDATE()  -- INSERT safety net; updates are app/trigger
```

Seed (Phase 2; ids start at 1 like the other status lookups):

| Id | Name |
| --- | --- |
| 1 | Created |
| 2 | PushedToProduction |
| 3 | Processing |
| 4 | Completed |

`CompletedEarly` still open (status vs column vs payload).

Ids and row data do not change; only names. App, EF, and any hard-coded `ProductionStatusTypeId = 3` (in carton) must switch with the schema.

---

## Appendix A — New table inventory

| Table | Area | Depends on | Notes |
| --- | --- | --- | --- |
| DataType | Component | — | Phase 1. Seed String, Int, Decimal. Notes used for seed display. |
| PropertyDefinition | Component | — | Shared across component / machine / packaging. Name UNIQUE. |
| UnitType | Component | DataType | Phase 1. DataType lives here, not on Unit. |
| Unit | Component | UnitType | “No unit” = a row, not null UnitId |
| ComponentType | Component | — | |
| ComponentTypeProperty | Component | type, definition, UnitType | Composite PK. UnitTypeId, not UnitId. |
| Component | Component | ComponentType | |
| Manufacturer | Component | — | Name varchar(50) |
| ManufacturerPart | Component | Component, Manufacturer | Add IsActive bit NOT NULL default 1 |
| ManufacturerPartProperty | Component | part, definition, Unit | Computed ValueDecimal. UnitId is the chosen unit in the type’s family. |
| PackagingType | Packaging | — | Phase 2a |
| PackagingTypeProperty | Packaging | type, definition, unit | |
| Packaging | Packaging | PackagingType | |
| PackagingProperty | Packaging | Packaging, definition | Composite PK |
| MachineType | Machines | — | Phase 2b |
| MachineTypeProperty | Machines | type, definition, unit | Unit FK |
| Machine | Machines | MachineType | |
| MachineProperty | Machines | Machine, definition | |
| MachineSlot | Machines | Machine | MachineSlotNumber varchar(10) |
| BuildType | BOM | — | Phase 2c |
| ProductBuildType | BOM | Product (existing), BuildType | Active bit |
| BillOfMaterials | BOM | ProductBuildType | Name, CreatedDate, RevisionNumber |
| BillOfMaterialsLineItem | BOM | BOM, Component | Quantity bigint. SortIndex still open. |
| BillOfMaterialsLineItemSlot | BOM | line item, MachineSlot | Keep surrogate PK |
| ManufacturerPartLot | Builds | ManufacturerPart, Packaging | Phase 2d. This is receive. PONumber nullability still open. |
| BuildStatus | Builds | — | Phase 2. Lookup, no Type. Seed 1 Created … 4 Completed. |
| Build | Builds | BOM, BuildType, BuildStatus | Notes + BuildStatusId + LastModified. CompletedEarly still open. |
| BuildStatusChange | Builds | Build, BuildStatus, User | Phase 2 |
| BarcodeBuild | Builds | Barcode (existing), Build | TimeFinished NULL |
| MachineSlotLotChange | Builds | BarcodeBuild, lot, slot, User | See appendix B |
| ProductionStatusChangeContext | Barcoded items | ProductionStatusChange, FilledCarton, Barcode | Phase 2e / 3 |
| NonBarcodedInfo | Barcoded items | — | Existing table. Phase 4 widens PK to bigint in place. |
| BarcodeNonBarcodedInfo | Barcoded items | Barcode, NonBarcodedInfo | Phase 4. Replaces `Barcode.NonBarcodedInfoId`. |

---

## Appendix B — MachineSlotLotChange usage (from diagram)

1. **Run start:** scan every loaded slot. Insert one change row per slot, all pointing at the first `BarcodeBuild` in that run (sequence 1 by insert).
2. **Reel/lot swap:** insert one row for that `MachineSlotId`, with `BarcodeBuildId` = the next board that will run (occupancy applies from that unit onward).
3. **What is on board X:** BOM slots for this build’s BOM. Among changes in this `BuildId` whose `BarcodeBuildId` is `<=` X’s `BarcodeBuildId`, take the latest row per `MachineSlotId`.
4. **Current machine map:** same query against the latest `BarcodeBuild` in the run.
5. **Which part of the batch had lot L in slot S:** from that change’s `BarcodeBuildId` until the next change on the same slot (or end of run).

---

## Appendix C — ProductionStatusChange payload rules (locked in discussion)

| Status | Context row? | Column |
| --- | --- | --- |
| In carton (existing type 3) | Yes | `FilledCartonId` |
| In assembly | Yes | `ParentBarcodeId` → `Barcode.BarcodeId` |
| Any other status | No | — |

On insert of an in-assembly change:

1. Insert `ProductionStatusChange` (child barcode is already `BarcodeId`).
2. Look up `AssemblyBarcode` where `ChildId` = that barcode.
3. Copy `ParentId` into `ParentBarcodeId`.
4. FK checks that parent barcode still exists.

Do not FK `AssemblyBarcode`. That table is current membership; history must survive a later remove.

---

## Appendix D — Pivoted property view typing (locked)

`vManufacturerPart` (and later packaging/machine views) get one column per `PropertyDefinition.Name`. Column SQL type comes from `DataType` via the type-property’s `Unit`, not from whether `ValueDecimal` parsed.

```text
ComponentTypeProperty.UnitTypeId → UnitType.DataTypeId
ManufacturerPartProperty.UnitId → Unit (must belong to that UnitType; app-enforced)
  Int, Decimal → column is decimal, sourced from ManufacturerPartProperty.ValueDecimal
  String       → column is varchar, sourced from ManufacturerPartProperty.Value
```

Int vs Decimal is not a different SQL column type. App validates integer-looking values; `ValueDecimal` stays `decimal(18,3)`.

**Different property → different `PropertyDefinitionId`.** That is a different view column, with its own type, as long as `Name` is unique (enforced). Reusing an id is “the same property on another component type,” which is one column. Sharing that definition across types is fine when they agree on String vs Int/Decimal (ohm vs kΩ is still numeric). The leftover edge case — same id, two types, two DataTypes — is not expected; the fix would be a second definition, not two types on one id.

**Not now: `Name_Id` as the view column alias** (`Resistance_47`). Unique names already make the alias unique. Suffixing the id would not split ohm vs kΩ anyway — that is the same `PropertyDefinitionId` with a different `Unit` on the type-property row, so it is still one column (correct). Expected differences are scaling/unit, not numeric vs string. Revisit only if we drop `UNIQUE(Name)` or start needing two columns for the same name.

Trigger still `CREATE OR ALTER VIEW` when `ComponentTypeProperty` changes, because that is when the column *list* or a column’s intended type can change.

---

## Change log (this document)

| Date | What changed |
| --- | --- |
| 2026-12-09 | First draft from current ChartDB export. Phase 1 = Component creates. Phase 3 = status-change cutover. |
| 2026-12-09 | Parsed `trg_ComponentTypeAttribute_RefreshView`: per-family view, not a mega-view. Still open: decimal-only pivot, CREATE OR ALTER on every CTA change. |
| 2026-12-09 | Locked: Manufacturer.Name varchar(50); IDENTITY on surrogate PKs; Property naming; two DataTypes only; always ValueDecimal; app-only type enforcement; PackagingProperty composite PK; Unit→MachineTypeProperty; TimeFinished NULL; ignore UnitOfMeasure. Still open: view decimal vs string, extra Notes columns. |
| 2026-12-09 | View typing: `ValueDecimal IS NULL` works per cell for display, not as a per-row SQL type. DataType still the way to emit typed pivot columns. |
| 2026-12-09 | Locked view typing via DataType. Different property = different PropertyDefinitionId and unique Name. UNIQUE on PropertyDefinition.Name. |
| 2026-12-09 | Not now: view column alias stays `Name`, not `Name_Id`. Unit/scaling differences share one column. |
| 2026-12-09 | Clarified: CREATE scripts are T-SQL for SSMS / SQL Server. Shapes in this doc stay sketches until we write the real batches. |
| 2026-12-09 | Added handoff section for the app/mockup agent: what to verify, what not to silently change. |
| 2026-12-09 | Mock check: three DataTypes (String/Int/Decimal); keep ChartDB widths; ManufacturerPart.IsActive; lots = ManufacturerPartLot; no extra Notes; Phase 2 ChartDB columns filled in. Still open: lot PONumber, BOM SortIndex, Build Status/CompletedEarly. Phase 3: confirm live SQL — EF may not map header FilledCartonId. |
| 2026-12-09 | NonBarcodedInfo is in this rollout: create empty in Phase 2f, data-preserving cutover in Phase 4 (same ids via IDENTITY_INSERT, then move barcode FK onto BarcodeNonBarcodedInfo). |
| 2026-12-09 | Phase 1 SSMS script added: docs/sql/phase1-component-tables.sql (USE placeholder db, unqualified names, DataType + None unit seed). |
| 2026-12-10 | Phase 1 marked done on ProcessFlowDB_Test. Phase 2 SSMS script added: docs/sql/phase2-remaining-tables.sql. |
| 2026-12-10 | Phase 3 SSMS script added: backfill ProductionStatusChangeContext, then drop ProductionStatusChange.FilledCartonId. App dual-write is not in this script. |
| 2026-12-10 | Phase 3 done on test DB. Phase 4 SSMS script added: copy NonBarcodedInfo → NonBarcodedRow (same ids), fill BarcodeNonBarcodedInfo, drop Barcode.NonBarcodedInfoId and old table. |
| 2026-12-10 | Phase 4 changed: keep NonBarcodedInfo, ALTER PK to bigint, drop empty NonBarcodedRow stand-ins, junction FKs to NonBarcodedInfo. |
| 2026-12-10 | Phase 6 planned: drop Type on ProductionStatusType and CartonStatusType; add BuildStatus + BuildStatusChange. Schema + app ship together in a downtime window. |
| 2026-12-10 | Clean re-run after restore: Phase 2 no longer creates NonBarcodedRow; BuildStatus is in Phase 2; Phase 4 only alters NonBarcodedInfo; Phase 6 is rename-only. Run 1 → 2 → 3 → 4 → 6. |
| 2026-12-10 | Phase 2 Build: add LastModified datetime NOT NULL. Keep BuildStatusId as int (not bigint). Description varchar(300); property Value varchar(100). |
| 2026-12-10 | GETDATE() defaults on insert/event stamps: BOM.CreatedDate, Build.CreatedDate, Build.LastModified, BarcodeBuild.TimeStarted, BuildStatusChange.TimeOfChange, MachineSlotLotChange.ChangeTimestamp. No default on BuildDate, ReceivedDate, TimeFinished. |
| 2026-12-10 | BuildStatus seed 1 Created, 2 PushedToProduction, 3 Processing, 4 Completed (not 0-based). Build.BuildStatusId default 1. |
| 2026-12-11 | Unit tables: DataType moves to UnitType; Unit.UnitTypeId replaces Unit.DataTypeId. |
| 2026-12-11 | ComponentTypeProperty.UnitTypeId (family). ManufacturerPartProperty.UnitId (chosen unit). Catch-up scripts removed; restore and re-run 1 → 2 → 3 → 4 → 6. |
