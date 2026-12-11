/* =====================================================================
   00_cleanup_old_streamlit_apps.sql
   ---------------------------------------------------------------------
   RUN AS : ACCOUNTADMIN
   PURPOSE: remove every old / test Streamlit app so we can deploy one
            clean app with file 05.

   SAFE: this removes ONLY Streamlit apps and the old code stage.
         Your databases, tables, data, roles and users are NOT touched.

   ---------------------------------------------------------------------
   LEARNING NOTES
   ---------------------------------------------------------------------
   Where old apps can be hiding:
   1. DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP
        from an earlier SQL or UI deploy.
   2. USER$<your_user>.PUBLIC.<long auto name>
        the private "Preview in workspace" app that Snowsight Workspaces
        creates in your personal database (USER$...). Only you can see
        it, and it is owned by your USER, not by a role.

   SHOW STREAMLITS IN ACCOUNT lists all of them, with name, database,
   schema and owner. Always look first, then drop.

   DROP vs UNDROP: a dropped app can usually be brought back for a short
   time with UNDROP STREAMLIT <name>; (Time Travel), so a mistake here
   isn't permanent straight away.
   ===================================================================== */

USE ROLE ACCOUNTADMIN;


/* ---------------------------------------------------------------------
   STEP 1. See every Streamlit app in the account
   Note the name, database_name, schema_name and owner of each row.
   --------------------------------------------------------------------- */
SHOW STREAMLITS IN ACCOUNT;


/* ---------------------------------------------------------------------
   STEP 2. Drop the old shared app (if it exists)
   IF EXISTS = no error if it isn't there.
   --------------------------------------------------------------------- */
DROP STREAMLIT IF EXISTS DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP;


/* ---------------------------------------------------------------------
   STEP 3. Drop the workspace preview app (personal database)
   Copy the exact name from STEP 1 (the row whose database_name starts
   with USER$). Double quotes keep the name exactly as shown.
   From your earlier output it was:
   --------------------------------------------------------------------- */
DROP STREAMLIT IF EXISTS USER$BHARATHREDDY2045.PUBLIC."STFCADD5DAA36A6DB6B55DBB6A642786B9897CB9FA";

/* If this gives "not authorized": that app is owned by your USER. Delete
   it from the UI instead (step 5), or run the same DROP after switching
   to a role that has access to your personal database. */


/* ---------------------------------------------------------------------
   STEP 4. Remove the old code stage, so file 05 starts clean
   (file 05 creates it again)
   --------------------------------------------------------------------- */
DROP STAGE IF EXISTS DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE;


/* ---------------------------------------------------------------------
   STEP 5. Clean up the Workspace folder (UI, not SQL)
   Snowsight -> Projects -> Workspaces -> My Workspace
   -> TABLE_EDITOR_APP folder -> "..." -> Delete
   (Keep demo.sql if you like. It is just a file and affects nothing.)
   We no longer deploy from Workspaces; file 05 deploys with pure SQL.
   --------------------------------------------------------------------- */


/* ---------------------------------------------------------------------
   STEP 6. Confirm. No TABLE_EDITOR_APP row should remain.
   --------------------------------------------------------------------- */
SHOW STREAMLITS IN ACCOUNT;


/* =====================================================================
   OPTIONAL - FULL RESET (deletes EVERYTHING this project created,
   INCLUDING TABLE DATA). Only for starting completely from zero.
   Remove the comment markers to run it.
   =====================================================================
USE ROLE ACCOUNTADMIN;
DROP DATABASE  IF EXISTS DB_ONE;      -- also drops its schemas, tables, stage and app
DROP DATABASE  IF EXISTS DB_TWO;
DROP USER      IF EXISTS EDITOR_USER1;
DROP USER      IF EXISTS VIEWER_USER1;
DROP ROLE      IF EXISTS APP_EDITOR;
DROP ROLE      IF EXISTS APP_VIEWER;
DROP ROLE      IF EXISTS APP_ADMIN;
DROP WAREHOUSE IF EXISTS APP_WH;
*/
