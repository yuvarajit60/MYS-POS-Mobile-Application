/*
  Adds Cancel Entry support for Sales (see CancelEntryService.SalesType).
  SALES already has CANCEL/CANCELUSERID/CANCELDATETIME (legacy desktop
  columns, pre-existing on every database), but no CANCELREMARKS — this
  brings it in line with SALESORDER/TRIPENTRY/DELIVERY_DETAILS/
  PAYMENT_DETAILS, which all gained one in 029_cancel_entry_and_ledger_updates.sql.

  Also folds in one straggler from 034_prod_catchup_to_test.sql: a
  2026-12-16 test-vs-prod object comparison found DB_AMS_ERP_SMS alone is
  still missing SALES.DCNO — every other column that catch-up script
  added landed fine on both prod tenants, just not this one. Harmless to
  include here even for a database that already has it (guarded the same
  way).

  Idempotent — safe to re-run.
*/

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'SALES' AND COLUMN_NAME = 'CANCELREMARKS')
    ALTER TABLE dbo.SALES ADD CANCELREMARKS NVARCHAR(500) NULL;
GO

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'SALES' AND COLUMN_NAME = 'DCNO')
    ALTER TABLE dbo.SALES ADD DCNO VARCHAR(15) NULL;
GO
