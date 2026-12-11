# Snowflake Table Editor (Streamlit in Snowflake)

A Streamlit app that runs **inside Snowflake** and lets business users edit table data in the browser, with two access levels:

| Role | In the app | In SQL worksheets |
|---|---|---|
| `APP_EDITOR` | Editable grid: add, change and delete rows, then **Save changes** | `SELECT`, `INSERT`, `UPDATE`, `DELETE` |
| `APP_VIEWER` | Read-only grid | `SELECT` only |
| `APP_ADMIN` | Owns everything (databases, tables, app, roles) | Everything, including changing table structure |

The app has three dropdowns: **Database → Schema → Table**.

```
DB_ONE.SCHEMA_ONE.EMPLOYEES          <- table
DB_ONE.SCHEMA_ONE.STREAMLIT_STAGE    <- holds the app files
DB_ONE.SCHEMA_ONE.TABLE_EDITOR_APP   <- the Streamlit app
DB_TWO.SCHEMA_TWO.PRODUCTS           <- table
```

---

## Repository contents

```
snowflake-table-editor/
├── README.md                              <- this guide
├── 00_cleanup_old_streamlit_apps.sql      <- optional: remove old or test apps
├── 01_account_setup.sql                   <- warehouse, roles, databases
├── 02_create_tables.sql                   <- schemas, tables, sample data
├── 03_grant_privileges.sql                <- editor and viewer table access
├── 04_create_users_and_assign_roles.sql   <- users, role grants, tests
├── 05_deploy_streamlit_app.sql            <- deploy the app (pure SQL)
├── streamlit_app.py                       <- the app code         (upload to stage)
├── environment.yml                        <- app packages         (upload to stage)
└── pyproject.toml                         <- container runtime only (not used by default)
```

Every file is commented line by line for learning.

---

## Before you start

- A Snowflake account and a user with the **ACCOUNTADMIN** role.
- Snowsight (the Snowflake web UI).
- All SQL is run in a **SQL worksheet**: **Projects → Workspaces → + Add new → SQL File**, or a classic worksheet.
- **How to run a file:** paste it in, then use **Run All** (or Ctrl/Cmd + Shift + Enter). To run one statement, put the cursor inside it and press Ctrl/Cmd + Enter. **Never select only part of a statement.**

---

## Step-by-step deployment

### STEP 0 — Clean up old apps (only if you tried before)

| | |
|---|---|
| File | `00_cleanup_old_streamlit_apps.sql` |
| Role | ACCOUNTADMIN |
| Does | Drops old Streamlit apps and the old code stage. **Data is not touched.** |

1. Run the file.
2. If a Workspaces folder called `TABLE_EDITOR_APP` exists, delete it: **Workspaces → folder → … → Delete**.

**Check:** `SHOW STREAMLITS IN ACCOUNT;` shows no `TABLE_EDITOR_APP`.

---

### STEP 1 — Account setup

| | |
|---|---|
| File | `01_account_setup.sql` |
| Role | ACCOUNTADMIN |
| Does | Creates warehouse `APP_WH`, roles `APP_ADMIN` / `APP_EDITOR` / `APP_VIEWER`, the role hierarchy, and databases `DB_ONE` and `DB_TWO`. Gives you `APP_ADMIN`. |

**Check:**
```sql
SHOW ROLES LIKE 'APP_%';      -- 3 rows
SHOW DATABASES LIKE 'DB_%';   -- DB_ONE, DB_TWO
```
Then **refresh the browser** so the `APP_ADMIN` role appears in your role menu.

---

### STEP 2 — Create the tables

| | |
|---|---|
| File | `02_create_tables.sql` |
| Role | APP_ADMIN |
| Does | Creates `SCHEMA_ONE` and `SCHEMA_TWO` and the tables `EMPLOYEES` and `PRODUCTS`, with sample rows |

**Check:** the two `SELECT` statements at the end return rows.

**Rule for every editable table:** it needs an `ID` column (`NUMBER AUTOINCREMENT`). `UPDATED_BY` and `UPDATED_AT` columns are optional but recommended.

---

### STEP 3 — Table privileges

| | |
|---|---|
| File | `03_grant_privileges.sql` |
| Role | APP_ADMIN |
| Does | Gives `APP_EDITOR` SELECT, INSERT, UPDATE and DELETE, and `APP_VIEWER` SELECT, on all current **and future** tables in both schemas |

**Check:** `SHOW GRANTS TO ROLE APP_EDITOR;` lists the table privileges.

---

### STEP 4 — Users and roles

| | |
|---|---|
| File | `04_create_users_and_assign_roles.sql` |
| Role | USERADMIN, then APP_ADMIN (the file switches for you) |
| Does | Creates `EDITOR_USER1` and `VIEWER_USER1`, grants the roles **directly to users** (including you as editor), and tests access |

1. **Change the placeholder passwords** before running.
2. Run the file.

**Check:** `SHOW GRANTS OF ROLE APP_EDITOR;` shows your user with `granted_to = USER`.

> The app only counts roles granted **directly** to a user. A user who has `APP_EDITOR` only through another role is treated as having no access.

---

### STEP 5 — Deploy the Streamlit app

| | |
|---|---|
| File | `05_deploy_streamlit_app.sql` |
| Role | APP_ADMIN |
| Does | Stage → upload → create the app → publish it → grant access |

Run this step in **parts**, because there's a manual upload in the middle.

**5.1 Create the stage.** Run **STEP 1** of the file (`CREATE STAGE ...`).

**5.2 Upload 2 files (by hand).**
1. In Snowsight, go to **Catalog → Database Explorer → DB_ONE → SCHEMA_ONE → Stages → STREAMLIT_STAGE**.
2. Click **+ Files** and select **`streamlit_app.py`** and **`environment.yml`**.
3. **Leave the path/folder box empty**, so the files go to the top of the stage.
4. Click **Upload**.

> File names must be **exact**. If your browser saved `streamlit_app (1).py`, rename it to `streamlit_app.py` before uploading.

**5.3 Check the upload.** Run **STEP 3** of the file:
```sql
ALTER STAGE STREAMLIT_STAGE REFRESH;
LIST @STREAMLIT_STAGE;
```
The `name` column must show exactly:
```
streamlit_stage/streamlit_app.py
streamlit_stage/environment.yml
```

**5.4 Create, publish, grant and verify.** Run **STEP 4 to STEP 7** of the file:

| Part | Statement | Purpose |
|---|---|---|
| STEP 4 | `CREATE OR REPLACE STREAMLIT ... FROM @stage ... RUNTIME_NAME = 'SYSTEM$WAREHOUSE_RUNTIME'` | Copies the files into a new app on the warehouse runtime |
| STEP 5 | `ALTER STREAMLIT ... ADD LIVE VERSION FROM LAST` | **Publishes** the app. Without it, the app isn't live |
| STEP 6 | `GRANT USAGE ON STREAMLIT ...` (×2) | Lets editors and viewers open it |
| STEP 7 | `SHOW` / `DESCRIBE` / `SHOW GRANTS` | Confirms everything |

**Check:** `SHOW STREAMLITS IN SCHEMA DB_ONE.SCHEMA_ONE;` shows `TABLE_EDITOR_APP` with owner `APP_ADMIN`.

---

### STEP 6 — Open and test the app

1. Go to **Projects → Streamlit → Table Editor**.
2. The header shows `User: <you> | Access: EDITOR`.
3. Pick **Database → Schema → Table**.
4. Edit a cell and click **Save changes**. You should see `Saved: 0 inserted, 1 updated, 0 deleted.`
5. Log in as `VIEWER_USER1`. That user should see a **read-only** grid.

Share the app with users by sending them the app's URL, or tell them to open **Projects → Streamlit**.

---

## Updating the app later

1. Edit `streamlit_app.py` (and commit it to GitHub).
2. Upload it to `STREAMLIT_STAGE` again, replacing the old file.
3. Re-run **STEP 4 to STEP 7** of `05_deploy_streamlit_app.sql`.

The app copies the files **once** when it's created, so changing the stage alone does nothing until you re-create the app. `CREATE OR REPLACE` removes the app's grants, which is why STEP 6 re-applies them.

---

## Day-to-day admin

**Give or remove access**
```sql
USE ROLE APP_ADMIN;
GRANT  ROLE APP_EDITOR TO   USER <NAME>;   -- can edit
GRANT  ROLE APP_VIEWER TO   USER <NAME>;   -- read only
REVOKE ROLE APP_EDITOR FROM USER <NAME>;   -- remove edit access
```
The app re-checks roles every 60 seconds.

**Add a new table.** Create it in `SCHEMA_ONE` or `SCHEMA_TWO`. It appears in the app within about 5 minutes, and the FUTURE grants cover it automatically.
```sql
CREATE TABLE DB_ONE.SCHEMA_ONE.MY_TABLE (
    ID         NUMBER AUTOINCREMENT START 1 INCREMENT 1 PRIMARY KEY,
    -- your columns ...
    UPDATED_BY VARCHAR(100),
    UPDATED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);
```

**Add a new database.** Add it to `DATABASES = [...]` in `streamlit_app.py`, then redeploy. Run the same grants as file 03 for the new database and schema.

---

## How it works

### Access model
```
ACCOUNTADMIN
   └── SYSADMIN
         └── APP_ADMIN          owns DBs, tables, app, and the two roles below
               ├── APP_EDITOR   granted directly to editor users
               └── APP_VIEWER   granted directly to viewer users
```
- **SQL access** needs all three "doors": `USAGE` on the database, `USAGE` on the schema, then `SELECT`/`INSERT`/`UPDATE`/`DELETE` on the table.
- **The app runs with owner's rights.** Every query runs as `APP_ADMIN`, so the app checks the viewer itself:
  1. `st.user.user_name` gives who is viewing.
  2. `SHOW GRANTS OF ROLE APP_EDITOR` / `APP_VIEWER` gives who holds each role.
  3. The result decides between the editable grid, the read-only grid and access denied.

### How a save works
1. `st.data_editor` returns the edited copy. Nothing is written yet.
2. On **Save changes**, the app compares the original with the edited copy:
   - a row with no `ID` → `INSERT` (`AUTOINCREMENT` assigns the ID)
   - a row with changed values → `UPDATE ... WHERE ID = n`
   - an `ID` that disappeared → `DELETE ... WHERE ID = n`
3. `UPDATED_BY` and `UPDATED_AT` are filled automatically.
4. `NOT NULL` columns are required.

### Runtime and files
| | Warehouse runtime (used) | Container runtime (optional) |
|---|---|---|
| Runs on | `APP_WH` | A compute pool |
| Package file | `environment.yml` | `pyproject.toml` |
| Set by | `RUNTIME_NAME = 'SYSTEM$WAREHOUSE_RUNTIME'` | `RUNTIME_NAME = 'SYSTEM$ST_CONTAINER_RUNTIME_PY3_11'` + `COMPUTE_POOL` |

`snowflake.yml` is **not** used. It's only for Workspaces and the Snowflake CLI.

---

## Troubleshooting

| Message | Cause and fix |
|---|---|
| `Missing MAIN_FILE` | `streamlit_app.py` isn't at the top of the stage, or it has a different name. Run `LIST @STREAMLIT_STAGE`, fix the upload, and re-run STEP 4. |
| `pyproject.toml file does not exist` | The app was created on the container runtime. Re-run STEP 4 to 7; STEP 4 sets the warehouse runtime. |
| `Streamlit ... does not exist or not authorized` | The app wasn't created, or another role owns it. Run `SHOW STREAMLITS IN ACCOUNT` as ACCOUNTADMIN. |
| `This app location is not accessible to the target owner role` | That's a Workspaces deploy with the wrong owner role or location. Use file 05 instead. |
| The app shows in a `USER$...` database | That's a private Workspaces preview, not a deployed app. Remove it with file 00. |
| `You do not have APP_EDITOR or APP_VIEWER access` | The role isn't granted **directly** to the user. Run `GRANT ROLE APP_EDITOR TO USER <you>`, wait a minute, then reload. |
| `Object does not exist or not authorized` (tables) | One of the three doors is missing. Re-run file 03. |
| `module 'streamlit' has no attribute 'data_editor'` | An old default Streamlit version was loaded. `environment.yml` must pin `streamlit=1.51.0` (or another supported version). Upload it again and re-run STEP 4 to 7. |
| `bad argument type for built-in operation` | An old app version. Deploy the current `streamlit_app.py`. |
| Table shows read-only for an editor | The table has no `ID` column. |

---

## Important notes
- The app is a **Snowflake object**. Closing worksheets, editors or browser tabs doesn't affect it.
- Deleting the **stage files** after deploying doesn't affect the app, because the files were copied in. Keep them anyway for the next update.
- **Never commit real passwords** to this repository. File 04 uses placeholders.
