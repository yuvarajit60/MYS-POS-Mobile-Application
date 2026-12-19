/*
  Adds a "Machine" flag to dbo.PRODUCT, used to split the product catalog
  between the two entry screens: ISMACHINE = 1 products only show up in
  Trip Entry's product picker (equipment billed by hours/meter), ISMACHINE
  = 0 (the default, so every existing product stays exactly where it is
  today) only show up in Sales Order's product picker. Enforced via
  ProductsController/ProductService.SearchAsync's new isMachine filter, not
  a DB constraint.

  Idempotent — safe to re-run.
*/

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'PRODUCT' AND COLUMN_NAME = 'ISMACHINE')
    ALTER TABLE dbo.PRODUCT ADD ISMACHINE BIT NOT NULL CONSTRAINT DF_PRODUCT_ISMACHINE DEFAULT 0;
GO
