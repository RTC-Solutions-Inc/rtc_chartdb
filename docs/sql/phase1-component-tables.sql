-- Phase 1: Component tables (create-only).
-- Clean run after restore: 1 → 2 → 3 → 4 → 6.
-- DataType → UnitType → Unit.
-- ComponentTypeProperty uses UnitType; ManufacturerPartProperty uses Unit.

USE ProcessFlowDB_Test;
GO

/* ---------- lookups ---------- */

CREATE TABLE DataType (
    DataTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(25) NOT NULL,
    Notes varchar(250) NULL,
    CONSTRAINT PK_DataType PRIMARY KEY CLUSTERED (DataTypeId)
);

CREATE TABLE PropertyDefinition (
    PropertyDefinitionId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    CONSTRAINT PK_PropertyDefinition PRIMARY KEY CLUSTERED (PropertyDefinitionId),
    CONSTRAINT UQ_PropertyDefinition_Name UNIQUE ([Name])
);

CREATE TABLE UnitType (
    UnitTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    Description varchar(300) NULL,
    DataTypeId bigint NOT NULL,
    CONSTRAINT PK_UnitType PRIMARY KEY CLUSTERED (UnitTypeId),
    CONSTRAINT FK_UnitType_DataType
        FOREIGN KEY (DataTypeId) REFERENCES DataType (DataTypeId)
);

CREATE TABLE Unit (
    UnitId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    Description varchar(200) NULL,
    Abbreviation varchar(5) NOT NULL,
    UnitTypeId bigint NOT NULL,
    CONSTRAINT PK_Unit PRIMARY KEY CLUSTERED (UnitId),
    CONSTRAINT FK_Unit_UnitType
        FOREIGN KEY (UnitTypeId) REFERENCES UnitType (UnitTypeId)
);

CREATE TABLE ComponentType (
    ComponentTypeId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    Description varchar(200) NULL,
    CONSTRAINT PK_ComponentType PRIMARY KEY CLUSTERED (ComponentTypeId)
);

CREATE TABLE ComponentTypeProperty (
    ComponentTypeId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    UnitTypeId bigint NOT NULL,
    IsRequired bit NOT NULL,
    CONSTRAINT PK_ComponentTypeProperty
        PRIMARY KEY CLUSTERED (ComponentTypeId, PropertyDefinitionId),
    CONSTRAINT FK_ComponentTypeProperty_ComponentType
        FOREIGN KEY (ComponentTypeId) REFERENCES ComponentType (ComponentTypeId),
    CONSTRAINT FK_ComponentTypeProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId),
    CONSTRAINT FK_ComponentTypeProperty_UnitType
        FOREIGN KEY (UnitTypeId) REFERENCES UnitType (UnitTypeId)
);

/* ---------- component / manufacturer ---------- */

CREATE TABLE Component (
    ComponentId bigint IDENTITY(1,1) NOT NULL,
    RTCPartNumber varchar(6) NOT NULL,
    Description varchar(250) NULL,
    ComponentTypeId bigint NOT NULL,
    CONSTRAINT PK_Component PRIMARY KEY CLUSTERED (ComponentId),
    CONSTRAINT FK_Component_ComponentType
        FOREIGN KEY (ComponentTypeId) REFERENCES ComponentType (ComponentTypeId)
);

CREATE TABLE Manufacturer (
    ManufacturerId bigint IDENTITY(1,1) NOT NULL,
    [Name] varchar(50) NOT NULL,
    CONSTRAINT PK_Manufacturer PRIMARY KEY CLUSTERED (ManufacturerId)
);

CREATE TABLE ManufacturerPart (
    ManufacturerPartId bigint IDENTITY(1,1) NOT NULL,
    ComponentId bigint NOT NULL,
    ManufacturerId bigint NOT NULL,
    ManufacturerPartNumber varchar(50) NOT NULL,
    Priority int NOT NULL,
    IsActive bit NOT NULL
        CONSTRAINT DF_ManufacturerPart_IsActive DEFAULT (1),
    CONSTRAINT PK_ManufacturerPart PRIMARY KEY CLUSTERED (ManufacturerPartId),
    CONSTRAINT FK_ManufacturerPart_Component
        FOREIGN KEY (ComponentId) REFERENCES Component (ComponentId),
    CONSTRAINT FK_ManufacturerPart_Manufacturer
        FOREIGN KEY (ManufacturerId) REFERENCES Manufacturer (ManufacturerId)
);

CREATE TABLE ManufacturerPartProperty (
    ManufacturerPartId bigint NOT NULL,
    PropertyDefinitionId bigint NOT NULL,
    [Value] varchar(100) NOT NULL,
    ValueDecimal AS (TRY_CONVERT(decimal(18, 3), [Value])) PERSISTED,
    UnitId bigint NOT NULL,
    CONSTRAINT PK_ManufacturerPartProperty
        PRIMARY KEY CLUSTERED (ManufacturerPartId, PropertyDefinitionId),
    CONSTRAINT FK_ManufacturerPartProperty_ManufacturerPart
        FOREIGN KEY (ManufacturerPartId) REFERENCES ManufacturerPart (ManufacturerPartId),
    CONSTRAINT FK_ManufacturerPartProperty_PropertyDefinition
        FOREIGN KEY (PropertyDefinitionId) REFERENCES PropertyDefinition (PropertyDefinitionId),
    CONSTRAINT FK_ManufacturerPartProperty_Unit
        FOREIGN KEY (UnitId) REFERENCES Unit (UnitId)
);
GO

/* ---------- seed ---------- */

INSERT INTO DataType ([Name], Notes) VALUES
    ('String',  NULL),
    ('Int',     NULL),
    ('Decimal', NULL);

INSERT INTO UnitType ([Name], Description, DataTypeId)
SELECT
    'None',
    'No unit',
    DataTypeId
FROM DataType
WHERE [Name] = 'String';

INSERT INTO Unit ([Name], Description, Abbreviation, UnitTypeId)
SELECT
    'None',
    'No unit',
    '',
    UnitTypeId
FROM UnitType
WHERE [Name] = 'None';
GO
