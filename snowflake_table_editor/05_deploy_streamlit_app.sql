/* =====================================================================
   05_deploy_streamlit_app.sql
   ---------------------------------------------------------------------
   RUN AS : APP_ADMIN
   PURPOSE: deploy streamlit_app.py as ONE shared, published app:
                DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP   (owner: APP_ADMIN)
            Pure SQL. No Workspaces, no "Preview in workspace".

   SAFE TO RE-RUN: run this whole file again any time you change
   streamlit_app.py. It rebuilds the app and re-applies the grants.

   ---------------------------------------------------------------------
   LEARNING NOTES
   ---------------------------------------------------------------------
   STREAMLIT IN SNOWFLAKE
       Streamlit is a Python library that turns a .py script into a web
       app. Snowflake hosts it: no server, no passwords in the code.

   A STREAMLIT APP IS A SNOWFLAKE OBJECT
       Like a table, it lives at DATABASE.SCHEMA.NAME and stays after you
       close any editor or worksheet.

   HOW THIS DEPLOY WORKS (4 moves)
       1. STAGE   - a file storage area inside Snowflake. We put the .py
                    file there.
       2. CREATE STREAMLIT ... FROM @stage
                  - Snowflake COPIES the files from the stage into the app,
                    once, at create time. Later changes to the stage do
                    NOT change the app until you create it again.
       3. ADD LIVE VERSION FROM LAST
                  - publishes the copied code as the app's live version.
                    Without this step the app exists but isn't live (this
                    is why it can look "not deployed").
       4. GRANT USAGE ON STREAMLIT
                  - lets EDITOR / VIEWER open it.

   OWNER'S RIGHTS
       The app runs every query as its owner (APP_ADMIN), so we create it
       while using APP_ADMIN. The app itself checks whether the viewer
       is an editor or a viewer (see streamlit_app.py).

   RUNTIME (where the Python code runs)
       WAREHOUSE runtime  - runs on APP_WH. Packages come from Snowflake's
                            Anaconda channel and are listed in environment.yml.
                            No compute pool needed.   <-- WE USE THIS
       CONTAINER runtime  - runs on a compute pool. Packages come from PyPI
                            and are listed in pyproject.toml.
       Some accounts default to CONTAINER, which gives the error
       "pyproject.toml file does not exist". We set
       RUNTIME_NAME = 'SYSTEM$WAREHOUSE_RUNTIME' explicitly to avoid it.

   FILES TO UPLOAD TO THE STAGE (2 files)
       streamlit_app.py  - the app code (MAIN_FILE)
       environment.yml   - the package list for the warehouse runtime
       (pyproject.toml is only for the container runtime; see the end
       of this file.)
       snowflake.yml is NOT needed. It is only for Workspaces and the
       Snowflake CLI, not for SQL deploys.
   ===================================================================== */

USE ROLE APP_ADMIN;          -- the app's owner = the role that creates it
USE WAREHOUSE APP_WH;
USE SCHEMA DB_ONE.SCHEMA_ONE;


/* ---------------------------------------------------------------------
   STEP 1. Create the stage that holds the code
   DIRECTORY  = (ENABLE = TRUE)            lets Snowsight list the files
   ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')   server-side encryption, which
                                           Streamlit expects on internal stages
   --------------------------------------------------------------------- */
CREATE STAGE IF NOT EXISTS STREAMLIT_STAGE
  DIRECTORY  = (ENABLE = TRUE)
  ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE');


/* ---------------------------------------------------------------------
   STEP 2. Upload streamlit_app.py AND environment.yml into the stage
           (do this by hand, then continue)
   ---------------------------------------------------------------------
   Snowsight UI:
     Catalog (or Data) -> Database Explorer -> DB_ONE -> SCHEMA_ONE
     -> Stages -> STREAMLIT_STAGE -> "+ Files"
     -> choose streamlit_app.py and environment.yml -> Upload
     Upload it at the TOP of the stage (leave the path / folder box empty).

   OR from your PC with SnowSQL / Snowflake CLI (PUT doesn't run in a
   Snowsight worksheet):
     PUT file://C:/path/to/streamlit_app.py @DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE
         AUTO_COMPRESS = FALSE OVERWRITE = TRUE;

   Updating later: upload the new file over the old one, then re-run
   this whole script.
   --------------------------------------------------------------------- */


/* ---------------------------------------------------------------------
   STEP 3. Check the upload
   The "name" column must show exactly these 2 rows:
       streamlit_stage/streamlit_app.py
       streamlit_stage/environment.yml
     - not inside a sub-folder
     - not streamlit_app.py.gz
   ALTER STAGE ... REFRESH updates the directory listing after a UI upload.
   --------------------------------------------------------------------- */
ALTER STAGE STREAMLIT_STAGE REFRESH;
LIST @STREAMLIT_STAGE;


/* ---------------------------------------------------------------------
   STEP 4. Create the app from the stage
   FROM            = where to copy the code from (no quotes around @stage)
   MAIN_FILE       = the entry-point file, a file name only (no "/" path)
   QUERY_WAREHOUSE = the warehouse the app's queries run on
   RUNTIME_NAME    = force the warehouse runtime (see LEARNING NOTES)
   TITLE           = the name users see
   OR REPLACE      = rebuild if it exists. This REMOVES grants, which
                     is why STEP 6 re-applies them.
   --------------------------------------------------------------------- */
CREATE OR REPLACE STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP
  FROM @DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE
  MAIN_FILE       = 'streamlit_app.py'
  RUNTIME_NAME    = 'SYSTEM$WAREHOUSE_RUNTIME'
  QUERY_WAREHOUSE = APP_WH
  TITLE           = 'Table Editor'
  COMMENT         = 'Shared table editor. EDITOR = edit, VIEWER = read only';


/* ---------------------------------------------------------------------
   STEP 5. Publish it (make the copied code the LIVE version)
   --------------------------------------------------------------------- */
ALTER STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP ADD LIVE VERSION FROM LAST;


/* ---------------------------------------------------------------------
   STEP 6. Who may open the app
   The app then decides: editor -> editable grid, viewer -> read-only.
   --------------------------------------------------------------------- */
GRANT USAGE ON STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP TO ROLE APP_EDITOR;
GRANT USAGE ON STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP TO ROLE APP_VIEWER;


/* ---------------------------------------------------------------------
   STEP 7. Verify
   SHOW: you should see TABLE_EDITOR_APP, database DB_ONE, schema
         SCHEMA_ONE, owner APP_ADMIN.
   DESCRIBE: shows the main file, the warehouse and the live version.
   --------------------------------------------------------------------- */
SHOW STREAMLITS IN SCHEMA DB_ONE.SCHEMA_ONE;
DESCRIBE STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP;
SHOW GRANTS ON STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP;


/* ---------------------------------------------------------------------
   OPENING THE APP
     Snowsight -> Projects -> Streamlit -> "Table Editor"
     (or send users the app URL from your browser)
   Users must hold APP_EDITOR or APP_VIEWER as a DIRECT grant (file 04).

   ---------------------------------------------------------------------
   IF STEP 4 FAILS ON YOUR ACCOUNT, use the legacy syntax instead.
   It needs no STEP 5, and the app keeps READING from the stage, so don't
   delete the stage file.

CREATE OR REPLACE STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP
  ROOT_LOCATION   = '@DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE'
  MAIN_FILE       = '/streamlit_app.py'
  QUERY_WAREHOUSE = APP_WH
  TITLE           = 'Table Editor';
   --------------------------------------------------------------------- */


/* ---------------------------------------------------------------------
   ALTERNATIVE: CONTAINER RUNTIME (only if you want it; not needed)
   1. Upload pyproject.toml to the stage as well.
   2. As ACCOUNTADMIN:
        GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE APP_ADMIN;
   3. Create the app with:

CREATE OR REPLACE STREAMLIT DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP
  FROM @DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE
  MAIN_FILE       = 'streamlit_app.py'
  RUNTIME_NAME    = 'SYSTEM$ST_CONTAINER_RUNTIME_PY3_11'
  COMPUTE_POOL    = SYSTEM_COMPUTE_POOL_CPU
  QUERY_WAREHOUSE = APP_WH
  TITLE           = 'Table Editor';
   Then run STEP 5 to STEP 7 as normal.
   --------------------------------------------------------------------- */
