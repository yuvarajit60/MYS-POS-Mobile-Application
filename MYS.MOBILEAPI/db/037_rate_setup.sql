/*
  Rate Setup feature: a general (all-customers) selling-price list per
  product, plus an optional per-customer override, both date-ranged
  (STARTDATE/ENDDATE, NULL end = open-ended) following the same convention
  as EMPLOYEE_VEHICLE_MAPPING.VALIDSTARTDATE/VALIDENDDATE. Both tables store
  the final effective RATE directly — DISCOUNTPERCENTAGE is optional and only
  informational (used by the entry form to auto-fill Rate from the
  product's MRP), never recomputed from at resolution time.

  Resolution used by ProductService.SearchAsync (today -> COALESCE):
    1. CUSTOMER_RATE_SETUP row for (CustomerId, ProductId) valid today
    2. PRODUCT_RATE_SETUP row for ProductId valid today
    3. PRODUCT.MRP (unchanged fallback)

  No overlapping date range is allowed for the same PRODUCTID (and, for the
  override table, the same CUSTOMERID+PRODUCTID) — enforced in
  RateSetupService/CustomerRateSetupService at insert time, not by a DB
  constraint (same approach as EmployeeVehicleMappingService).
*/

IF OBJECT_ID(N'dbo.PRODUCT_RATE_SETUP', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.PRODUCT_RATE_SETUP
    (
        RATESETUPID         INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        PRODUCTID           INT NOT NULL,
        RATE                DECIMAL(18,2) NOT NULL,
        DISCOUNTPERCENTAGE  DECIMAL(5,2) NULL,
        STARTDATE           DATE NOT NULL,
        ENDDATE             DATE NULL,
        STATUS              BIT NOT NULL CONSTRAINT DF_PRODUCT_RATE_SETUP_STATUS DEFAULT 1,
        CREATEDUSERID       INT NULL,
        CREATEDDATETIME     DATETIME NULL CONSTRAINT DF_PRODUCT_RATE_SETUP_CREATEDDATETIME DEFAULT GETDATE(),
        MODIFIEDUSERID      INT NULL,
        MODIFIEDDATETIME    DATETIME NULL
    );
END
GO

IF OBJECT_ID(N'dbo.CUSTOMER_RATE_SETUP', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CUSTOMER_RATE_SETUP
    (
        CUSTOMERRATESETUPID INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        CUSTOMERID          INT NOT NULL,
        PRODUCTID           INT NOT NULL,
        RATE                DECIMAL(18,2) NOT NULL,
        DISCOUNTPERCENTAGE  DECIMAL(5,2) NULL,
        STARTDATE           DATE NOT NULL,
        ENDDATE             DATE NULL,
        STATUS              BIT NOT NULL CONSTRAINT DF_CUSTOMER_RATE_SETUP_STATUS DEFAULT 1,
        CREATEDUSERID       INT NULL,
        CREATEDDATETIME     DATETIME NULL CONSTRAINT DF_CUSTOMER_RATE_SETUP_CREATEDDATETIME DEFAULT GETDATE(),
        MODIFIEDUSERID      INT NULL,
        MODIFIEDDATETIME    DATETIME NULL
    );
END
GO
