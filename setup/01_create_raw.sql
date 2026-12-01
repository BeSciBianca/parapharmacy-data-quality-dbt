-- setup/01_create_raw.sql
-- Creates the database, warehouse, RAW schema, a file format, a stage for files,
-- and the raw inventory table, then loads the CSV.
-- Run in a Snowsight worksheet, in two parts:
--   1. Run everything above the COPY INTO statement.
--   2. Upload data/raw/inventory_snapshots.csv to the stage RAW_FILES, then run COPY INTO.
-- Uses ACCOUNTADMIN for simplicity (e.g. on a trial account). If dbt connects with
-- another role, that role needs to read RAW.INVENTORY_SNAPSHOTS and create schemas
-- in PARAPHARMACY_DQ.

USE ROLE ACCOUNTADMIN;

CREATE WAREHOUSE IF NOT EXISTS TRANSFORMING
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE;
USE WAREHOUSE TRANSFORMING;

CREATE DATABASE IF NOT EXISTS PARAPHARMACY_DQ;
USE DATABASE PARAPHARMACY_DQ;

CREATE SCHEMA IF NOT EXISTS RAW;
USE SCHEMA RAW;

-- How to read the CSV: skip the header line; values may be wrapped in "quotes"
-- (needed if a product name contains a comma)
CREATE OR REPLACE FILE FORMAT CSV_WITH_HEADER
  TYPE = CSV
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"';

-- A place inside Snowflake to hold the uploaded file
CREATE STAGE IF NOT EXISTS RAW_FILES
  FILE_FORMAT = CSV_WITH_HEADER;

-- The raw table: every column is text, as delivered.
-- Column order must match the CSV header.
CREATE OR REPLACE TABLE INVENTORY_SNAPSHOTS (
  snapshot_dt    VARCHAR,
  branch_hash    VARCHAR,
  lot_id         VARCHAR,
  product_id     VARCHAR,
  product_name   VARCHAR,
  family_cd      VARCHAR,
  storage_zone   VARCHAR,
  date_type      VARCHAR,
  expiry_dt      VARCHAR,
  prc_list       VARCHAR,
  disc_rate      VARCHAR,
  prc_sale       VARCHAR,
  pack_size      VARCHAR,
  pack_unit      VARCHAR,
  ppu_100        VARCHAR,
  qty_recv       VARCHAR,
  qty_listed     VARCHAR,
  qty_sold       VARCHAR,
  qty_remaining  VARCHAR
);


-- Part 2: after uploading data/raw/inventory_snapshots.csv to @RAW_FILES:

COPY INTO PARAPHARMACY_DQ.RAW.INVENTORY_SNAPSHOTS
  FROM @PARAPHARMACY_DQ.RAW.RAW_FILES
  FILES = ('inventory_snapshots.csv')
  FILE_FORMAT = (FORMAT_NAME = 'PARAPHARMACY_DQ.RAW.CSV_WITH_HEADER');
