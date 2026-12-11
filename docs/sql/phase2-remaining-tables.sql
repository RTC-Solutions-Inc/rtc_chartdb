-- Phase 2: remaining new tables (create-only).
-- Clean run after restore: 1 → 2 → 3 → 4 → 6.
-- Requires Phase 1 plus existing Product, Barcode, FilledCarton,
-- ProductionStatusChange, and [User].
-- Does not create NonBarcodedRow. Junction is Phase 4.
-- Does not drop live columns. No data backfill (Phase 3 / 4).
-- Seeds BuildStatus 1–4 and defaults Build.BuildStatusId to 1 (Created).

USE ProcessFlowDB_Test;
GO

/* ---------- 2a. Packaging ---------- */

CREATE TABLE PackagingType (
    PackagingTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    Description varchar(200) NULL,
    CONSTRAINT PK_PackagingType PRIMARY KEY CLUSTERED (PackagingTypeId)
);

CREATE TABLE PackagingTypeProperty (
    PackagingTypeId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    UnitId bigint NOT NULL,
    IsRequired bit NOT NULL,
    CONSTRAINT PK_PackagingTypeProperty
        PRIMARY KEY CLUSTERED (PackagingTypeId, PropertyDefinitionId),
    CONSTRAINT FK_PackagingTypeProperty_PackagingType
        FOREIGN KEY (PackagingTypeId) REFERENCES PackagingType (PackagingTypeId),
    CONSTRAINT FK_PackagingTypeProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId),
    CONSTRAINT FK_PackagingTypeProperty_Unit
        FOREIGN KEY (UnitId) REFERENCES Unit (UnitId)
);

CREATE TABLE Packaging (
    PackagingId bigint IDENTITY(1,1) NOT NULL,
    PackagingTypeId bigint NOT NULL,
    [Name] varchar(50) NOT NULL,
    CONSTRAINT PK_Packaging PRIMARY KEY CLUSTERED (PackagingId),
    CONSTRAINT FK_Packaging_PackagingType
        FOREIGN KEY (PackagingTypeId) REFERENCES PackagingType (PackagingTypeId)
);

CREATE TABLE PackagingProperty (
    PackagingId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    [Value] varchar(100) NOT NULL,
    ValueDecimal AS (TRY_CONVERT(decimal(18, 3), [Value])) PERSISTED,
    CONSTRAINT PK_PackagingProperty
        PRIMARY KEY CLUSTERED (PackagingId, PropertyDefinitionId),
    CONSTRAINT FK_PackagingProperty_Packaging
        FOREIGN KEY (PackagingId) REFERENCES Packaging (PackagingId),
    CONSTRAINT FK_PackagingProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId)
);

/* ---------- 2b. Machines ---------- */

CREATE TABLE MachineType (
    MachineTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(25) NOT NULL,
    Description varchar(250) NULL,
    CONSTRAINT PK_MachineType PRIMARY KEY CLUSTERED (MachineTypeId)
);

CREATE TABLE MachineTypeProperty (
    MachineTypeId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    UnitId bigint NOT NULL,
    IsRequired bit NOT NULL,
    CONSTRAINT PK_MachineTypeProperty
        PRIMARY KEY CLUSTERED (MachineTypeId, PropertyDefinitionId),
    CONSTRAINT FK_MachineTypeProperty_MachineType
        FOREIGN KEY (MachineTypeId) REFERENCES MachineType (MachineTypeId),
    CONSTRAINT FK_MachineTypeProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId),
    CONSTRAINT FK_MachineTypeProperty_Unit
        FOREIGN KEY (UnitId) REFERENCES Unit (UnitId)
);

CREATE TABLE Machine (
    MachineId bigint IDENTITY(1,1) NOT NULL,
    MachineTypeId bigint NOT NULL,
    [Name] varchar(25) NOT NULL,
    CONSTRAINT PK_Machine PRIMARY KEY CLUSTERED (MachineId),
    CONSTRAINT FK_Machine_MachineType
        FOREIGN KEY (MachineTypeId) REFERENCES MachineType (MachineTypeId)
);

CREATE TABLE MachineProperty (
    MachineId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    [Value] varchar(100) NOT NULL,
    ValueDecimal AS (TRY_CONVERT(decimal(18, 3), [Value])) PERSISTED,
    CONSTRAINT PK_MachineProperty
        PRIMARY KEY CLUSTERED (MachineId, PropertyDefinitionId),
    CONSTRAINT FK_MachineProperty_Machine
        FOREIGN KEY (MachineId) REFERENCES Machine (MachineId),
    CONSTRAINT FK_MachineProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId)
);

CREATE TABLE MachineSlot (
    MachineSlotId bigint IDENTITY(1,1) NOT NULL,
    MachineId bigint NOT NULL,
    MachineSlotNumber varchar(10) NOT NULL,
    SlotBarcodeNumber varchar(10) NOT NULL,
    CONSTRAINT PK_MachineSlot PRIMARY KEY CLUSTERED (MachineSlotId),
    CONSTRAINT FK_MachineSlot_Machine
        FOREIGN KEY (MachineId) REFERENCES Machine (MachineId)
);

/* ---------- 2c. BOM ---------- */

CREATE TABLE BuildType (
    BuildTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    CONSTRAINT PK_BuildType PRIMARY KEY CLUSTERED (BuildTypeId)
);

CREATE TABLE ProductBuildType (
    ProductBuildTypeId bigint IDENTITY(1,1) NOT NULL,
    ProductId int NOT NULL,
    BuildTypeId bigint NOT NULL,
    Active bit NOT NULL,
    CONSTRAINT PK_ProductBuildType PRIMARY KEY CLUSTERED (ProductBuildTypeId),
    CONSTRAINT FK_ProductBuildType_Product
        FOREIGN KEY (ProductId) REFERENCES Product (ProductId),
    CONSTRAINT FK_ProductBuildType_BuildType
        FOREIGN KEY (BuildTypeId) REFERENCES BuildType (BuildTypeId)
);

CREATE TABLE BillOfMaterials (
    BillOfMaterialsId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    ProductBuildTypeId bigint NOT NULL,
    CreatedDate datetime NOT NULL
        CONSTRAINT DF_BillOfMaterials_CreatedDate DEFAULT (GETDATE()),
    RevisionNumber int NOT NULL,
    CONSTRAINT PK_BillOfMaterials PRIMARY KEY CLUSTERED (BillOfMaterialsId),
    CONSTRAINT FK_BillOfMaterials_ProductBuildType
        FOREIGN KEY (ProductBuildTypeId) REFERENCES ProductBuildType (ProductBuildTypeId)
);

CREATE TABLE BillOfMaterialsLineItem (
    BillOfMaterialsLineItemId bigint IDENTITY(1,1) NOT NULL,
    BillOfMaterialsId bigint NOT NULL,
    Quantity bigint NOT NULL,
    ComponentId bigint NOT NULL,
    CONSTRAINT PK_BillOfMaterialsLineItem PRIMARY KEY CLUSTERED (BillOfMaterialsLineItemId),
    CONSTRAINT FK_BillOfMaterialsLineItem_BillOfMaterials
        FOREIGN KEY (BillOfMaterialsId) REFERENCES BillOfMaterials (BillOfMaterialsId),
    CONSTRAINT FK_BillOfMaterialsLineItem_Component
        FOREIGN KEY (ComponentId) REFERENCES Component (ComponentId)
);

CREATE TABLE BillOfMaterialsLineItemSlot (
    BillOfMaterialsLineItemSlotId bigint IDENTITY(1,1) NOT NULL,
    BillOfMaterialsLineItemId bigint NOT NULL,
    MachineSlotId bigint NOT NULL,
    CONSTRAINT PK_BillOfMaterialsLineItemSlot PRIMARY KEY CLUSTERED (BillOfMaterialsLineItemSlotId),
    CONSTRAINT FK_BillOfMaterialsLineItemSlot_LineItem
        FOREIGN KEY (BillOfMaterialsLineItemId) REFERENCES BillOfMaterialsLineItem (BillOfMaterialsLineItemId),
    CONSTRAINT FK_BillOfMaterialsLineItemSlot_MachineSlot
        FOREIGN KEY (MachineSlotId) REFERENCES MachineSlot (MachineSlotId)
);

/* ---------- 2d. Builds and lots ---------- */

CREATE TABLE BuildStatus (
    BuildStatusId int IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    Description varchar(300) NULL,
    CONSTRAINT PK_BuildStatus PRIMARY KEY CLUSTERED (BuildStatusId)
);

CREATE TABLE ManufacturerPartLot (
    ManufacturerPartLotId bigint IDENTITY(1,1) NOT NULL,
    LotCode varchar(50) NOT NULL,
    ManufacturerPartId bigint NOT NULL,
    ReceivedDate smalldatetime NOT NULL,
    Quantity int NOT NULL,
    PackagingId bigint NOT NULL,
    PONumber varchar(50) NOT NULL,
    CONSTRAINT PK_ManufacturerPartLot PRIMARY KEY CLUSTERED (ManufacturerPartLotId),
    CONSTRAINT FK_ManufacturerPartLot_ManufacturerPart
        FOREIGN KEY (ManufacturerPartId) REFERENCES ManufacturerPart (ManufacturerPartId),
    CONSTRAINT FK_ManufacturerPartLot_Packaging
        FOREIGN KEY (PackagingId) REFERENCES Packaging (PackagingId)
);

CREATE TABLE Build (
    BuildId bigint IDENTITY(1,1) NOT NULL,
    BillOfMaterialsId bigint NOT NULL,
    CreatedDate datetime NOT NULL
        CONSTRAINT DF_Build_CreatedDate DEFAULT (GETDATE()),
    BuildNumber varchar(20) NOT NULL,
    BuildDate datetime NOT NULL,
    Notes varchar(500) NULL,
    ExpectedQuantity int NOT NULL,
    BuildTypeId bigint NOT NULL,
    BuildStatusId int NOT NULL
        CONSTRAINT DF_Build_BuildStatusId DEFAULT (1),
    LastModified datetime NOT NULL
        CONSTRAINT DF_Build_LastModified DEFAULT (GETDATE()),
    CONSTRAINT PK_Build PRIMARY KEY CLUSTERED (BuildId),
    CONSTRAINT FK_Build_BillOfMaterials
        FOREIGN KEY (BillOfMaterialsId) REFERENCES BillOfMaterials (BillOfMaterialsId),
    CONSTRAINT FK_Build_BuildType
        FOREIGN KEY (BuildTypeId) REFERENCES BuildType (BuildTypeId),
    CONSTRAINT FK_Build_BuildStatus
        FOREIGN KEY (BuildStatusId) REFERENCES BuildStatus (BuildStatusId)
);

CREATE TABLE BuildStatusChange (
    BuildStatusChangeId bigint IDENTITY(1,1) NOT NULL,
    BuildId bigint NOT NULL,
    BuildStatusId int NOT NULL,
    TimeOfChange datetime NOT NULL
        CONSTRAINT DF_BuildStatusChange_TimeOfChange DEFAULT (GETDATE()),
    UserId int NOT NULL,
    CONSTRAINT PK_BuildStatusChange PRIMARY KEY CLUSTERED (BuildStatusChangeId),
    CONSTRAINT FK_BuildStatusChange_Build
        FOREIGN KEY (BuildId) REFERENCES Build (BuildId),
    CONSTRAINT FK_BuildStatusChange_BuildStatus
        FOREIGN KEY (BuildStatusId) REFERENCES BuildStatus (BuildStatusId),
    CONSTRAINT FK_BuildStatusChange_User
        FOREIGN KEY (UserId) REFERENCES [User] (UserId)
);

CREATE TABLE BarcodeBuild (
    BarcodeBuildId bigint IDENTITY(1,1) NOT NULL,
    BarcodeId bigint NOT NULL,
    BuildId bigint NOT NULL,
    TimeStarted datetime NOT NULL
        CONSTRAINT DF_BarcodeBuild_TimeStarted DEFAULT (GETDATE()),
    TimeFinished datetime NULL,
    CONSTRAINT PK_BarcodeBuild PRIMARY KEY CLUSTERED (BarcodeBuildId),
    CONSTRAINT FK_BarcodeBuild_Barcode
        FOREIGN KEY (BarcodeId) REFERENCES Barcode (BarcodeId),
    CONSTRAINT FK_BarcodeBuild_Build
        FOREIGN KEY (BuildId) REFERENCES Build (BuildId)
);

CREATE TABLE MachineSlotLotChange (
    MachineSlotLotChangeId bigint IDENTITY(1,1) NOT NULL,
    BarcodeBuildId bigint NOT NULL,
    ManufacturerPartLotId bigint NOT NULL,
    MachineSlotId bigint NOT NULL,
    ChangeTimestamp datetime NOT NULL
        CONSTRAINT DF_MachineSlotLotChange_ChangeTimestamp DEFAULT (GETDATE()),
    UserId int NOT NULL,
    CONSTRAINT PK_MachineSlotLotChange PRIMARY KEY CLUSTERED (MachineSlotLotChangeId),
    CONSTRAINT FK_MachineSlotLotChange_BarcodeBuild
        FOREIGN KEY (BarcodeBuildId) REFERENCES BarcodeBuild (BarcodeBuildId),
    CONSTRAINT FK_MachineSlotLotChange_ManufacturerPartLot
        FOREIGN KEY (ManufacturerPartLotId) REFERENCES ManufacturerPartLot (ManufacturerPartLotId),
    CONSTRAINT FK_MachineSlotLotChange_MachineSlot
        FOREIGN KEY (MachineSlotId) REFERENCES MachineSlot (MachineSlotId),
    CONSTRAINT FK_MachineSlotLotChange_User
        FOREIGN KEY (UserId) REFERENCES [User] (UserId)
);

/* ---------- 2e. Status-change context (empty; do not drop FilledCartonId) ---------- */

CREATE TABLE ProductionStatusChangeContext (
    ProductionStatusChangeId bigint NOT NULL,
    FilledCartonId bigint NULL,
    ParentBarcodeId bigint NULL,
    CONSTRAINT PK_ProductionStatusChangeContext
        PRIMARY KEY CLUSTERED (ProductionStatusChangeId),
    CONSTRAINT FK_ProductionStatusChangeContext_ProductionStatusChange
        FOREIGN KEY (ProductionStatusChangeId)
        REFERENCES ProductionStatusChange (ProductionStatusChangeId),
    CONSTRAINT FK_ProductionStatusChangeContext_FilledCarton
        FOREIGN KEY (FilledCartonId) REFERENCES FilledCarton (FilledCartonId),
    CONSTRAINT FK_ProductionStatusChangeContext_ParentBarcode
        FOREIGN KEY (ParentBarcodeId) REFERENCES Barcode (BarcodeId),
    CONSTRAINT CK_ProductionStatusChangeContext_OneTarget CHECK (
        (CASE WHEN FilledCartonId IS NOT NULL THEN 1 ELSE 0 END
       + CASE WHEN ParentBarcodeId IS NOT NULL THEN 1 ELSE 0 END) = 1
    )
);

CREATE INDEX IX_PSCContext_FilledCartonId
    ON ProductionStatusChangeContext (FilledCartonId)
    WHERE FilledCartonId IS NOT NULL;

CREATE INDEX IX_PSCContext_ParentBarcodeId
    ON ProductionStatusChangeContext (ParentBarcodeId)
    WHERE ParentBarcodeId IS NOT NULL;
GO

/* ---------- seed BuildStatus (ids start at 1, same as other status lookups) ---------- */

SET IDENTITY_INSERT BuildStatus ON;

INSERT INTO BuildStatus (BuildStatusId, [Name], Description) VALUES
    (1, 'Created',            NULL),
    (2, 'PushedToProduction', NULL),
    (3, 'Processing',         NULL),
    (4, 'Completed',          NULL);

SET IDENTITY_INSERT BuildStatus OFF;
GO
