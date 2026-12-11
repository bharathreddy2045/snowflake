/* =====================================================================
   01_account_setup.sql
   ---------------------------------------------------------------------
   RUN AS : ACCOUNTADMIN   (the top-level admin role in a Snowflake account)
   RUN    : once, the whole file, top to bottom
   CREATES: 1 warehouse, 3 custom roles, 2 databases

   ---------------------------------------------------------------------
   LEARNING NOTES - core Snowflake concepts used in this file
   ---------------------------------------------------------------------
   WAREHOUSE  = the compute engine (CPU + memory) that runs your queries.
                Storage and compute are separate in Snowflake: tables just
                sit in storage and cost nothing to "run"; you pay for the
                warehouse only while it is running.

   ROLE       = a named bundle of privileges. In Snowflake you never grant
                privileges to a user directly - you grant them to a ROLE,
                then grant the ROLE to users. This is called RBAC
                (Role-Based Access Control).

   ROLE HIERARCHY
              = a role can be granted to another role. The parent role then
                inherits every privilege of the child role.
                Our hierarchy:
                    ACCOUNTADMIN
                        └── SYSADMIN
                              └── APP_ADMIN
                                    ├── APP_EDITOR
                                    └── APP_VIEWER
                Best practice: every custom role should roll up to SYSADMIN
                so system admins can always manage the objects.

   OWNERSHIP  = every object (database, table, role, app...) has exactly one
                owner role. The owner has full control: alter, drop, and
                grant access to others.

   System roles Snowflake gives you out of the box:
     ACCOUNTADMIN  - everything (use sparingly)
     SECURITYADMIN - manages grants
     USERADMIN     - creates users and roles
     SYSADMIN      - creates warehouses, databases, and other objects
     PUBLIC        - granted to every user automatically
   ===================================================================== */

USE ROLE ACCOUNTADMIN;   -- switch the current session to the ACCOUNTADMIN role


/* ---------------------------------------------------------------------
   STEP 1. Create the warehouse (compute)
   ---------------------------------------------------------------------
   WAREHOUSE_SIZE = 'XSMALL'   smallest and cheapest size (1 credit per hour).
                               Plenty for an editing app.
   AUTO_SUSPEND = 60           pause after 60 seconds idle, so you stop paying.
   AUTO_RESUME = TRUE          start automatically when a query arrives.
   INITIALLY_SUSPENDED = TRUE  don't start (or bill) right after creation.
   IF NOT EXISTS               makes the script safe to re-run: no error if it
                               already exists.
   --------------------------------------------------------------------- */
CREATE WAREHOUSE IF NOT EXISTS APP_WH
  WAREHOUSE_SIZE      = 'XSMALL'
  AUTO_SUSPEND        = 60
  AUTO_RESUME         = TRUE
  INITIALLY_SUSPENDED = TRUE;


/* ---------------------------------------------------------------------
   STEP 2. Create the 3 custom roles
   ---------------------------------------------------------------------
   APP_ADMIN  : the "builder" role. Owns the databases, tables and app.
   APP_EDITOR : business users who may add, change and delete rows.
   APP_VIEWER : business users who may only read rows.
   --------------------------------------------------------------------- */
CREATE ROLE IF NOT EXISTS APP_ADMIN  COMMENT = 'Owns DBs, tables and the Streamlit app';
CREATE ROLE IF NOT EXISTS APP_EDITOR COMMENT = 'Can read and edit table data';
CREATE ROLE IF NOT EXISTS APP_VIEWER COMMENT = 'Can only read table data';


/* ---------------------------------------------------------------------
   STEP 3. Build the role hierarchy
   ---------------------------------------------------------------------
   "GRANT ROLE child TO ROLE parent" means the parent inherits the
   child's privileges. So APP_ADMIN can do everything EDITOR/VIEWER can,
   and SYSADMIN can do everything APP_ADMIN can.
   --------------------------------------------------------------------- */
GRANT ROLE APP_VIEWER TO ROLE APP_ADMIN;
GRANT ROLE APP_EDITOR TO ROLE APP_ADMIN;
GRANT ROLE APP_ADMIN  TO ROLE SYSADMIN;


/* ---------------------------------------------------------------------
   STEP 4. Make APP_ADMIN the OWNER of the EDITOR and VIEWER roles
   ---------------------------------------------------------------------
   Why?
   (a) The owner of a role can grant that role to users. So APP_ADMIN can
       give users access without needing ACCOUNTADMIN every time.
   (b) The Streamlit app runs as APP_ADMIN and must run
       "SHOW GRANTS OF ROLE APP_EDITOR" to find out who the editors are.
       The owner is allowed to see that.
   COPY CURRENT GRANTS keeps any grants that already exist on the role.
   --------------------------------------------------------------------- */
GRANT OWNERSHIP ON ROLE APP_EDITOR TO ROLE APP_ADMIN COPY CURRENT GRANTS;
GRANT OWNERSHIP ON ROLE APP_VIEWER TO ROLE APP_ADMIN COPY CURRENT GRANTS;


/* ---------------------------------------------------------------------
   STEP 5. Give yourself (the person running this script) APP_ADMIN
   ---------------------------------------------------------------------
   SET creates a SESSION VARIABLE. $MY_USER reads it back.
   IDENTIFIER($MY_USER) tells Snowflake to treat the variable's value as an
   object name (a user name here) instead of a text string.
   --------------------------------------------------------------------- */
SET MY_USER = CURRENT_USER();
GRANT ROLE APP_ADMIN TO USER IDENTIFIER($MY_USER);


/* ---------------------------------------------------------------------
   STEP 6. Warehouse privileges
   ---------------------------------------------------------------------
   USAGE   = may run queries on this warehouse.
   OPERATE = may also start or suspend it manually.
   Without USAGE on some warehouse, a role cannot run any query at all.
   --------------------------------------------------------------------- */
GRANT USAGE, OPERATE ON WAREHOUSE APP_WH TO ROLE APP_ADMIN;
GRANT USAGE          ON WAREHOUSE APP_WH TO ROLE APP_EDITOR;
GRANT USAGE          ON WAREHOUSE APP_WH TO ROLE APP_VIEWER;


/* ---------------------------------------------------------------------
   STEP 7. Create the 2 databases and hand them to APP_ADMIN
   ---------------------------------------------------------------------
   Object path in Snowflake:   DATABASE . SCHEMA . TABLE
                               e.g. DB_ONE.SCHEMA_ONE.EMPLOYEES
   DB_ONE also holds the Streamlit app.
   After OWNERSHIP moves to APP_ADMIN, everything APP_ADMIN creates inside
   (schemas, tables) is owned by APP_ADMIN too.
   --------------------------------------------------------------------- */
CREATE DATABASE IF NOT EXISTS DB_ONE;
CREATE DATABASE IF NOT EXISTS DB_TWO;
GRANT OWNERSHIP ON DATABASE DB_ONE TO ROLE APP_ADMIN COPY CURRENT GRANTS;
GRANT OWNERSHIP ON DATABASE DB_TWO TO ROLE APP_ADMIN COPY CURRENT GRANTS;


/* ---------------------------------------------------------------------
   STEP 8. Allow the app owner to read session context
   ---------------------------------------------------------------------
   Streamlit apps run with OWNER'S RIGHTS (as APP_ADMIN, not as the
   person viewing the app). Inside such apps, context functions like
   CURRENT_USER() need the global READ SESSION privilege.
   Only ACCOUNTADMIN can grant account-level privileges like this one.
   --------------------------------------------------------------------- */
GRANT READ SESSION ON ACCOUNT TO ROLE APP_ADMIN;


/* ---------------------------------------------------------------------
   CHECK: you should see APP_ADMIN, APP_EDITOR, APP_VIEWER
   --------------------------------------------------------------------- */
SHOW ROLES LIKE 'APP_%';
SHOW DATABASES LIKE 'DB_%';
