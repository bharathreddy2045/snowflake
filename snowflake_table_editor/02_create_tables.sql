/* =====================================================================
   02_create_tables.sql
   ---------------------------------------------------------------------
   RUN AS : APP_ADMIN
   CREATES: DB_ONE.SCHEMA_ONE.EMPLOYEES   and   DB_TWO.SCHEMA_TWO.PRODUCTS

   ---------------------------------------------------------------------
   LEARNING NOTES
   ---------------------------------------------------------------------
   SCHEMA = a folder inside a database that groups tables, views, stages,
            and apps. Every database gets PUBLIC and INFORMATION_SCHEMA
            automatically. We create our own instead.

   Why create the tables as APP_ADMIN?
            The role that creates an object becomes its OWNER. We want
            APP_ADMIN (not ACCOUNTADMIN) to own the tables, so the app,
            which runs as APP_ADMIN, can manage them.

   RULES FOR A TABLE THE APP CAN EDIT
     1. An ID column = a unique key for each row. The app uses it to know
        which row to UPDATE or DELETE. AUTOINCREMENT makes Snowflake fill
        it in automatically (1, 2, 3 ...), so users never type it.
     2. UPDATED_BY / UPDATED_AT = "audit columns". The app writes who
        changed the row and when. Optional, but strongly recommended.
     3. NOT NULL columns are treated as "required" by the app: it refuses
        to save a row with that cell empty.

   NOTE: Snowflake does NOT enforce PRIMARY KEY (or UNIQUE) constraints.
         They only document intent. AUTOINCREMENT is what keeps IDs unique.
   ===================================================================== */

USE ROLE APP_ADMIN;      -- become the owner role
USE WAREHOUSE APP_WH;    -- INSERT statements need compute


/* =====================================================================
   DATABASE 1 / SCHEMA 1
   ===================================================================== */
CREATE SCHEMA IF NOT EXISTS DB_ONE.SCHEMA_ONE;

/* Data types used:
     NUMBER(12,2)  = up to 12 digits, 2 after the decimal point (money)
     VARCHAR(100)  = text, max 100 characters
     BOOLEAN       = TRUE / FALSE (shown as a checkbox in the app)
     TIMESTAMP_NTZ = date + time, "No Time Zone"
   DEFAULT = the value used when an INSERT doesn't supply one. */
CREATE TABLE IF NOT EXISTS DB_ONE.SCHEMA_ONE.EMPLOYEES (
    ID          NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,  -- row key (never edited)
    NAME        VARCHAR(100)  NOT NULL,                                 -- required in the app
    DEPARTMENT  VARCHAR(50),
    SALARY      NUMBER(12,2),
    IS_ACTIVE   BOOLEAN       DEFAULT TRUE,
    UPDATED_BY  VARCHAR(100),                                           -- filled by the app
    UPDATED_AT  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()               -- filled by the app
);

/* Sample rows. ID is not listed, so AUTOINCREMENT fills it.
   UPDATED_AT is not listed, so its DEFAULT fills it. */
INSERT INTO DB_ONE.SCHEMA_ONE.EMPLOYEES (NAME, DEPARTMENT, SALARY, IS_ACTIVE, UPDATED_BY)
VALUES
  ('Asha Rao',   'Finance', 75000, TRUE, 'SETUP'),
  ('Ravi Kumar', 'IT',      90000, TRUE, 'SETUP'),
  ('Meena Iyer', 'HR',      62000, TRUE, 'SETUP');


/* =====================================================================
   DATABASE 2 / SCHEMA 2
   ===================================================================== */
CREATE SCHEMA IF NOT EXISTS DB_TWO.SCHEMA_TWO;

CREATE TABLE IF NOT EXISTS DB_TWO.SCHEMA_TWO.PRODUCTS (
    ID            NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    PRODUCT_NAME  VARCHAR(100)  NOT NULL,
    CATEGORY      VARCHAR(50),
    PRICE         NUMBER(12,2),
    IN_STOCK      BOOLEAN       DEFAULT TRUE,
    UPDATED_BY    VARCHAR(100),
    UPDATED_AT    TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

INSERT INTO DB_TWO.SCHEMA_TWO.PRODUCTS (PRODUCT_NAME, CATEGORY, PRICE, IN_STOCK, UPDATED_BY)
VALUES
  ('Laptop',  'Electronics', 65000, TRUE,  'SETUP'),
  ('Chair',   'Furniture',    4500, TRUE,  'SETUP'),
  ('Monitor', 'Electronics', 12000, FALSE, 'SETUP');


/* ---------------------------------------------------------------------
   ADDING YOUR OWN TABLE LATER
   Copy this pattern into either schema. The app picks it up within
   about 5 minutes (its table list is cached), and the FUTURE grants in
   file 03 give EDITOR/VIEWER access automatically.

   CREATE TABLE DB_ONE.SCHEMA_ONE.MY_TABLE (
       ID         NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
       ...your columns...,
       UPDATED_BY VARCHAR(100),
       UPDATED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
   );
   --------------------------------------------------------------------- */

-- CHECK
SELECT * FROM DB_ONE.SCHEMA_ONE.EMPLOYEES ORDER BY ID;
SELECT * FROM DB_TWO.SCHEMA_TWO.PRODUCTS  ORDER BY ID;
