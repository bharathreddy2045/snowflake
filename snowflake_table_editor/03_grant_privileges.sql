/* =====================================================================
   03_grant_privileges.sql
   ---------------------------------------------------------------------
   RUN AS : APP_ADMIN (owner of the databases, so it may grant on them)
   PURPOSE: EDITOR = read + write rows,  VIEWER = read only

   ---------------------------------------------------------------------
   LEARNING NOTES - how Snowflake access works ("the 3 doors")
   ---------------------------------------------------------------------
   To read a table, a role needs a privilege at EVERY level of the path:
       USAGE  on the DATABASE   -> door 1: may enter the database
       USAGE  on the SCHEMA     -> door 2: may enter the schema
       SELECT on the TABLE      -> door 3: may read the table
   Missing any one of them gives "Object does not exist or not authorized".

   Table privileges:
       SELECT = read rows        INSERT = add rows
       UPDATE = change rows      DELETE = remove rows
   (Changing the table STRUCTURE, like ALTER or DROP, is only for the
   OWNER, APP_ADMIN. Editors can change data, not structure.)

   ALL TABLES IN SCHEMA    = applies to tables that exist right now.
   FUTURE TABLES IN SCHEMA = applies automatically to tables created later.
   You usually want both.

   WHERE THESE GRANTS MATTER
   - In SQL worksheets: they decide exactly what each role can run.
   - In the Streamlit app: the app runs as APP_ADMIN (owner's rights), so
     the app itself decides edit vs read-only by checking the user's role
     (see streamlit_app.py). These grants keep direct SQL access
     consistent with what the app allows.
   ===================================================================== */

USE ROLE APP_ADMIN;


/* =====================================================================
   DATABASE 1 / SCHEMA 1
   ===================================================================== */

-- Doors 1 and 2: let both roles enter the database and the schema
GRANT USAGE ON DATABASE DB_ONE            TO ROLE APP_EDITOR;
GRANT USAGE ON DATABASE DB_ONE            TO ROLE APP_VIEWER;
GRANT USAGE ON SCHEMA   DB_ONE.SCHEMA_ONE TO ROLE APP_EDITOR;
GRANT USAGE ON SCHEMA   DB_ONE.SCHEMA_ONE TO ROLE APP_VIEWER;

-- Door 3 for VIEWER: read only (existing tables + future tables)
GRANT SELECT ON ALL    TABLES IN SCHEMA DB_ONE.SCHEMA_ONE TO ROLE APP_VIEWER;
GRANT SELECT ON FUTURE TABLES IN SCHEMA DB_ONE.SCHEMA_ONE TO ROLE APP_VIEWER;

-- Door 3 for EDITOR: read + write (existing tables + future tables)
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL    TABLES IN SCHEMA DB_ONE.SCHEMA_ONE TO ROLE APP_EDITOR;
GRANT SELECT, INSERT, UPDATE, DELETE ON FUTURE TABLES IN SCHEMA DB_ONE.SCHEMA_ONE TO ROLE APP_EDITOR;


/* =====================================================================
   DATABASE 2 / SCHEMA 2  (same pattern)
   ===================================================================== */
GRANT USAGE ON DATABASE DB_TWO            TO ROLE APP_EDITOR;
GRANT USAGE ON DATABASE DB_TWO            TO ROLE APP_VIEWER;
GRANT USAGE ON SCHEMA   DB_TWO.SCHEMA_TWO TO ROLE APP_EDITOR;
GRANT USAGE ON SCHEMA   DB_TWO.SCHEMA_TWO TO ROLE APP_VIEWER;

GRANT SELECT ON ALL    TABLES IN SCHEMA DB_TWO.SCHEMA_TWO TO ROLE APP_VIEWER;
GRANT SELECT ON FUTURE TABLES IN SCHEMA DB_TWO.SCHEMA_TWO TO ROLE APP_VIEWER;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL    TABLES IN SCHEMA DB_TWO.SCHEMA_TWO TO ROLE APP_EDITOR;
GRANT SELECT, INSERT, UPDATE, DELETE ON FUTURE TABLES IN SCHEMA DB_TWO.SCHEMA_TWO TO ROLE APP_EDITOR;


/* ---------------------------------------------------------------------
   NEW SCHEMA LATER?
   Copy one block above and replace the database/schema names.
   Without it, users can't reach that schema from SQL worksheets (the
   app can still show it, because the app runs as APP_ADMIN).
   --------------------------------------------------------------------- */

-- CHECK: list every privilege each role now holds
SHOW GRANTS TO ROLE APP_EDITOR;
SHOW GRANTS TO ROLE APP_VIEWER;
SHOW FUTURE GRANTS IN SCHEMA DB_ONE.SCHEMA_ONE;
