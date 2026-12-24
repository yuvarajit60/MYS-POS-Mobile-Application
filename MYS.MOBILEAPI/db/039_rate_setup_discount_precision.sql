/*
  Widens DISCOUNTPERCENTAGE from DECIMAL(5,2) to DECIMAL(7,4) on both Rate
  Setup tables. Root cause: typing a Rate directly reverse-computes a
  Discount% (see RateSetupRowTile/_onRateChanged in the Flutter app), and
  with only 2 decimal places of Discount% precision, re-deriving Rate from
  that rounded Discount% server-side (RateSetupService/
  CustomerRateSetupService.UpsertAsync) doesn't always land back on the
  exact Rate the admin typed — e.g. typing 940 for a 990 MRP product
  reverse-computes to 5.05%, which recomputes to 940.005, rounding up to
  940.01 once stored. 4 decimal places shrinks that worst-case error to a
  fraction of a paisa, far below the 2-decimal Rate display.

  Idempotent — only alters if the column isn't already DECIMAL(7,4).
*/

IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_NAME = 'PRODUCT_RATE_SETUP' AND COLUMN_NAME = 'DISCOUNTPERCENTAGE'
      AND (NUMERIC_PRECISION <> 7 OR NUMERIC_SCALE <> 4)
)
    ALTER TABLE dbo.PRODUCT_RATE_SETUP ALTER COLUMN DISCOUNTPERCENTAGE DECIMAL(7,4) NULL;
GO

IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_NAME = 'CUSTOMER_RATE_SETUP' AND COLUMN_NAME = 'DISCOUNTPERCENTAGE'
      AND (NUMERIC_PRECISION <> 7 OR NUMERIC_SCALE <> 4)
)
    ALTER TABLE dbo.CUSTOMER_RATE_SETUP ALTER COLUMN DISCOUNTPERCENTAGE DECIMAL(7,4) NULL;
GO
