/* =====================================================================
   04_create_users_and_assign_roles.sql
   ---------------------------------------------------------------------
   RUN AS : USERADMIN (to create users), then APP_ADMIN (to grant roles)
   PURPOSE: create sample users, give each a role, test that it works.

   ---------------------------------------------------------------------
   LEARNING NOTES
   ---------------------------------------------------------------------
   USER = a login (a person or a service). Users hold no privileges of
          their own; they get them only through the roles granted to them.

   DEFAULT_ROLE / DEFAULT_WAREHOUSE
          what the user's session starts with after logging in. The user
          can switch roles any time with USE ROLE, or from the Snowsight
          menu.

   *** IMPORTANT FOR THIS APP ***
   Grant APP_EDITOR / APP_VIEWER DIRECTLY to users ("TO USER ...").
   The app finds out who may edit by running SHOW GRANTS OF ROLE, and only
   DIRECT user grants appear there. A user who gets APP_EDITOR only through
   another role (for example via APP_ADMIN) is treated as "no access" by
   the app.

   SECURITY: the passwords below are placeholders. MUST_CHANGE_PASSWORD
   forces a new password at first login. Never commit real passwords to
   GitHub.
   ===================================================================== */


/* ---------------------------------------------------------------------
   STEP 1. Create users (USERADMIN is the system role for this)
   --------------------------------------------------------------------- */
USE ROLE USERADMIN;

CREATE USER IF NOT EXISTS EDITOR_USER1
  PASSWORD             = 'ChangeMe_Editor#2026'   -- placeholder: change it
  MUST_CHANGE_PASSWORD = TRUE
  DEFAULT_ROLE         = APP_EDITOR
  DEFAULT_WAREHOUSE    = APP_WH;

CREATE USER IF NOT EXISTS VIEWER_USER1
  PASSWORD             = 'ChangeMe_Viewer#2026'   -- placeholder: change it
  MUST_CHANGE_PASSWORD = TRUE
  DEFAULT_ROLE         = APP_VIEWER
  DEFAULT_WAREHOUSE    = APP_WH;


/* ---------------------------------------------------------------------
   STEP 2. Give each user a role
   APP_ADMIN owns APP_EDITOR and APP_VIEWER (file 01, step 4), so it is
   allowed to grant them.
   --------------------------------------------------------------------- */
USE ROLE APP_ADMIN;

GRANT ROLE APP_EDITOR TO USER EDITOR_USER1;
GRANT ROLE APP_VIEWER TO USER VIEWER_USER1;

-- You (the admin) also need a DIRECT grant to use the app as an editor.
SET MY_USER = CURRENT_USER();
GRANT ROLE APP_EDITOR TO USER IDENTIFIER($MY_USER);

/* Managing real users later:
     GRANT  ROLE APP_EDITOR TO   USER <USER_NAME>;   -- can edit
     GRANT  ROLE APP_VIEWER TO   USER <USER_NAME>;   -- read only
     REVOKE ROLE APP_EDITOR FROM USER <USER_NAME>;   -- remove edit access
   The app re-checks roles every 60 seconds, so changes show up within
   a minute. */


/* ---------------------------------------------------------------------
   STEP 3. Verify who holds each role
   Look for rows with granted_to = USER.
   --------------------------------------------------------------------- */
SHOW GRANTS OF ROLE APP_EDITOR;
SHOW GRANTS OF ROLE APP_VIEWER;


/* ---------------------------------------------------------------------
   STEP 4. Test the privileges from SQL
   (You can switch to these roles because they roll up to APP_ADMIN.)
   --------------------------------------------------------------------- */

-- VIEWER: SELECT works, UPDATE must fail
USE ROLE APP_VIEWER;
USE WAREHOUSE APP_WH;
SELECT * FROM DB_ONE.SCHEMA_ONE.EMPLOYEES;
SELECT * FROM DB_TWO.SCHEMA_TWO.PRODUCTS;
-- Remove the "--" to see it fail with "Insufficient privileges":
-- UPDATE DB_ONE.SCHEMA_ONE.EMPLOYEES SET SALARY = 1 WHERE ID = 1;

-- EDITOR: SELECT and UPDATE both work
USE ROLE APP_EDITOR;
SELECT * FROM DB_TWO.SCHEMA_TWO.PRODUCTS;
UPDATE DB_ONE.SCHEMA_ONE.EMPLOYEES SET UPDATED_BY = 'TEST_EDITOR' WHERE ID = 1;
SELECT * FROM DB_ONE.SCHEMA_ONE.EMPLOYEES WHERE ID = 1;

-- Back to the admin role
USE ROLE APP_ADMIN;
