/*
  Adds Cancel Entry support for Sales (see CancelEntryService.SalesType).
  SALES already has CANCEL/CANCELUSERID/CANCELDATETIME (legacy desktop
  columns, pre-existing on every database), but no CANCELREMARKS — this
  brings it in line with SALESORDER/TRIPENTRY/DELIVERY_DETAILS/
  PAYMENT_DETAILS, which all gained one in 029_cancel_entry_and_ledger_updates.sql.

  Idempotent — safe to re-run.
*/

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'SALES' AND COLUMN_NAME = 'CANCELREMARKS')
    ALTER TABLE dbo.SALES ADD CANCELREMARKS NVARCHAR(500) NULL;
GO
