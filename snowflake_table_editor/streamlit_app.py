"""
=======================================================================
streamlit_app.py  -  Table Editor (Streamlit in Snowflake)
=======================================================================

WHAT THIS APP DOES
    1. Works out WHO is viewing the app and whether they are an EDITOR,
       a VIEWER, or neither.
    2. Shows three dropdowns: Database -> Schema -> Table.
    3. EDITOR: an editable grid (change cells, add rows, delete rows)
       plus a "Save changes" button that writes INSERT / UPDATE / DELETE
       statements to Snowflake.
       VIEWER: a read-only grid.

HOW STREAMLIT RUNS A SCRIPT  (the most important idea to learn)
    Streamlit runs this whole file from TOP TO BOTTOM every time the user
    does anything: picks a dropdown value, clicks a button, edits a cell.
    That is called a "rerun".
    - Ordinary Python variables are rebuilt from scratch on every rerun.
    - st.session_state is a dictionary that SURVIVES reruns. Use it to
      remember things between clicks.
    - @st.cache_data remembers a function's result, so slow queries are
      not repeated on every rerun.

OWNER'S RIGHTS  (security idea)
    In Snowflake, the app runs every query as its OWNER role (APP_ADMIN),
    not as the viewer. The database can't tell editors from viewers inside
    the app, so the app checks it itself:
        user granted APP_EDITOR -> editable grid
        user granted APP_VIEWER -> read-only grid
        neither                 -> access denied

TABLE RULES  (for a table to be editable)
    - an ID column (unique key, for example NUMBER AUTOINCREMENT)
    - optional UPDATED_BY / UPDATED_AT columns, which the app fills in
=======================================================================
"""

# =====================================================================
# IMPORTS - bringing in code written by others (libraries / modules)
# =====================================================================

# datetime: Python's built-in module for dates and times.
# We use it to recognise date/time values and turn them into SQL text
# such as '2026-12-11 10:30:00'.
import datetime

# Decimal: Python's exact-precision number type (no rounding errors,
# unlike float). Snowflake NUMBER(12,2) columns can arrive as Decimal
# values. Some Streamlit widgets can't handle Decimal, so we convert
# them to float for display.
from decimal import Decimal

# pandas: THE Python library for tables of data. Its main object is the
# DataFrame (rows + named columns, like an Excel sheet in memory).
# By convention it is imported as "pd".
#   df["NAME"]        -> one column (a pandas "Series")
#   df[condition]     -> only the rows where the condition is True
#   df.iterrows()     -> loop over rows one at a time
import pandas as pd

# streamlit: turns Python into a web app. Each st.something(...) call
# draws something on the page: a title, a dropdown, a table, a button.
# By convention it is imported as "st".
import streamlit as st

# Snowpark: Snowflake's Python API. Inside Streamlit in Snowflake there's
# no need to log in. get_active_session() returns a session that is
# already connected (as the app owner).
#   session.sql("...").collect()  -> run SQL, get a list of Row objects
#   session.table("DB.SCH.TBL")   -> a lazy reference to a table
#   .to_pandas()                  -> download the result as a DataFrame
from snowflake.snowpark.context import get_active_session


# =====================================================================
# SETTINGS - constants (ALL_CAPS names by convention). Change them here.
# =====================================================================
DATABASES = ["DB_ONE", "DB_TWO"]          # databases shown in the first dropdown
KEY_COL = "ID"                            # unique row key in every editable table
AUDIT_COLS = ["UPDATED_BY", "UPDATED_AT"] # filled by the app, not by users
EDITOR_ROLE = "APP_EDITOR"
VIEWER_ROLE = "APP_VIEWER"

# Page setup. This must be the first Streamlit command.
# layout="wide" uses the full browser width (good for tables).
st.set_page_config(page_title="Table Editor", layout="wide")

# One connected Snowflake session, reused by every function below.
session = get_active_session()

# Version safety net: older Streamlit versions called these functions
# st.experimental_data_editor and st.experimental_rerun. getattr() picks
# whichever one exists, so the app still runs if an old version is loaded.
# (The real fix is pinning streamlit in environment.yml.)
data_editor = getattr(st, "data_editor", None) or getattr(st, "experimental_data_editor")
rerun = getattr(st, "rerun", None) or getattr(st, "experimental_rerun")


# =====================================================================
# SMALL HELPER
# =====================================================================
def row_dict(r) -> dict:
    """
    Turn a Snowpark Row into a plain dict with clean, lowercase keys.

    SHOW / DESCRIBE commands return column names such as "name" or
    "granted_to", sometimes wrapped in double quotes. Stripping the quotes
    and lower-casing lets us always read d["name"], whatever the format.

    This is a "dict comprehension": {key: value for ... in ...}
    """
    return {k.strip('"').lower(): v for k, v in r.as_dict().items()}


# =====================================================================
# 1. WHO IS THE VIEWER?  (authorisation)
# =====================================================================
def get_viewer_name() -> str:
    """
    Return the Snowflake user name of the person viewing the app.

    st.user holds the viewer's identity. Older Streamlit versions call it
    st.experimental_user, and expose user_name as an attribute (u.user_name)
    or as a key (u["user_name"]). We try each way until one works, which is
    a simple defensive-coding pattern.
    getattr(obj, "name", None) = obj.name, or None if it doesn't exist.
    """
    user_obj = getattr(st, "user", None) or getattr(st, "experimental_user", None)

    # A tuple of small anonymous functions (lambdas), each one a different
    # way to read user_name.
    for getter in (lambda u: u.user_name, lambda u: u["user_name"], lambda u: u.get("user_name")):
        try:
            name = getter(user_obj)
            if name:
                return str(name).upper()   # Snowflake user names are uppercase
        except Exception:
            pass                           # that way failed; try the next one
    return ""                              # unknown user


@st.cache_data(ttl=60)   # cache the result for 60 seconds (ttl = time to live)
def users_with_role(role: str) -> set:
    """
    Return the set of users who were granted `role` DIRECTLY.

    "SHOW GRANTS OF ROLE X" lists everyone and everything holding role X.
    Each row has granted_to (USER or ROLE) and grantee_name.
    We keep only the USER rows.

    A set (not a list) because we only need fast "is X in it?" checks.
    Thanks to the cache, role changes show up in the app within 60 seconds.
    """
    users = set()
    for r in session.sql(f"SHOW GRANTS OF ROLE {role}").collect():
        d = row_dict(r)
        if str(d.get("granted_to", "")).upper() == "USER":
            users.add(str(d.get("grantee_name", "")).upper())
    return users


def get_access_level(user: str) -> str:
    """
    Decide this user's access: "EDITOR", "VIEWER" or "NONE".
    EDITOR is checked first, so a user with both roles gets EDITOR.
    If the check itself fails (for example missing privileges), fail SAFE
    by falling back to read-only instead of crashing.
    """
    try:
        if user in users_with_role(EDITOR_ROLE):
            return "EDITOR"
        if user in users_with_role(VIEWER_ROLE):
            return "VIEWER"
    except Exception as e:
        st.warning(f"Could not check roles, opening read-only. ({e})")
        return "VIEWER"
    return "NONE"


# =====================================================================
# 2. DISCOVERING SCHEMAS, TABLES AND COLUMNS  (metadata)
# =====================================================================
# Cached for 300 seconds (5 minutes): metadata rarely changes, and
# caching makes the dropdowns instant.

@st.cache_data(ttl=300)
def list_schemas(db: str) -> list:
    """All schemas in a database, except Snowflake's built-in ones."""
    rows = session.sql(f"SHOW SCHEMAS IN DATABASE {db}").collect()
    names = [row_dict(r)["name"] for r in rows]          # list comprehension
    return sorted(n for n in names if n not in ("INFORMATION_SCHEMA", "PUBLIC"))


@st.cache_data(ttl=300)
def list_tables(db: str, schema: str) -> list:
    """All table names in DB.SCHEMA, sorted A to Z."""
    rows = session.sql(f"SHOW TABLES IN SCHEMA {db}.{schema}").collect()
    return sorted(row_dict(r)["name"] for r in rows)


@st.cache_data(ttl=300)
def table_columns(full_name: str) -> pd.DataFrame:
    """
    Describe a table's columns: name, nullable (YES/NO) and data type.

    DESCRIBE TABLE returns one row per column, with fields like
    "name", "type" and "null?" ('Y' or 'N').
    We build a list of dicts, then turn it into a DataFrame, which makes
    later filtering easy, for example "the NOT NULL columns".
    """
    out = []
    for r in session.sql(f"DESCRIBE TABLE {full_name}").collect():
        d = row_dict(r)
        out.append({
            "COLUMN_NAME": str(d.get("name")),
            "IS_NULLABLE": "YES" if str(d.get("null?", "Y")).upper() == "Y" else "NO",
            "DATA_TYPE": str(d.get("type")),
        })
    return pd.DataFrame(out)


# =====================================================================
# 3. LOADING DATA AND PREPARING VALUES
# =====================================================================
def load_data(full_name: str, has_key: bool) -> pd.DataFrame:
    """
    Read the whole table into a pandas DataFrame.

    session.table(...) is LAZY: nothing runs until .to_pandas(), which
    executes the query on the warehouse and downloads the rows.
    Not cached on purpose: we always want the latest data.
    """
    t = session.table(full_name)
    df = (t.sort(KEY_COL) if has_key else t).to_pandas()   # sort by ID if there is one

    # Clean-up 1: Decimal -> float.
    # dtype == object means "mixed Python objects" (Decimal values end up
    # there). .map(func) applies func to every cell of the column.
    for c in df.columns:
        if df[c].dtype == object and df[c].map(lambda x: isinstance(x, Decimal)).any():
            df[c] = df[c].map(lambda x: float(x) if isinstance(x, Decimal) else x)

    # Clean-up 2: make sure the ID column is numeric.
    # errors="coerce" turns anything unconvertible into NaN instead of
    # raising an error.
    if has_key:
        df[KEY_COL] = pd.to_numeric(df[KEY_COL], errors="coerce")
    return df


def to_py(v):
    """
    Convert a pandas / numpy value into a plain Python value.

    Values from a DataFrame are numpy types (numpy.int64, numpy.bool_,
    pandas.Timestamp ...), not plain int, bool or datetime. Many functions
    only accept plain Python types, so we convert first.
      - pd.isna(v) is True for every kind of "missing" value: None, NaN,
        NaT. Those become None (SQL NULL).
      - numpy scalars have .item(), which returns the plain Python value.
    """
    if v is None:
        return None
    try:
        if pd.isna(v):
            return None
    except (TypeError, ValueError):
        pass                       # pd.isna can't handle some types; ignore
    if isinstance(v, pd.Timestamp):
        return v.to_pydatetime()
    return v.item() if hasattr(v, "item") else v


def sql_lit(v) -> str:
    """
    Turn a Python value into SQL literal text, ready to put inside a query.

        None            -> NULL
        True / False    -> TRUE / FALSE
        42, 3.5         -> 42, 3.5
        datetime / date -> '2026-12-11 10:30:00'
        "O'Brien"       -> 'O''Brien'

    SECURITY NOTE (SQL injection): we build SQL as text, so user-typed
    text must never break out of its quotes. Inside SQL quotes, a single
    quote is written as two single quotes (''), and a backslash is
    escaped as \\\\. That keeps "O'Brien" (or anything nastier) as plain
    data.
    NOTE: bool is checked BEFORE int, because in Python True is also an int.
    """
    v = to_py(v)
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "TRUE" if v else "FALSE"
    if isinstance(v, (int, Decimal)):
        return str(v)
    if isinstance(v, float):
        return repr(v)               # repr keeps full precision
    if isinstance(v, datetime.datetime):
        return "'" + v.isoformat(sep=" ") + "'"
    if isinstance(v, datetime.date):
        return "'" + v.isoformat() + "'"
    text = str(v).replace("\\", "\\\\").replace("'", "''")
    return "'" + text + "'"


def values_differ(a, b) -> bool:
    """
    True if two cell values are different.
    Two "missing" values (None vs NaN) count as the same, so an
    untouched empty cell is not treated as a change.
    """
    a, b = to_py(a), to_py(b)
    if a is None and b is None:
        return False
    return a != b


# =====================================================================
# 4. SAVING: compare "before" and "after", then write only the differences
# =====================================================================
def save_changes(table, original, edited, editable_cols, required_cols, cols_present, user):
    """
    Compare the ORIGINAL DataFrame (loaded from Snowflake) with the EDITED
    one (returned by st.data_editor), then:
        rows with no ID       -> INSERT  (brand-new rows)
        rows with changed data -> UPDATE (only rows that really changed)
        IDs that disappeared  -> DELETE  (rows the user removed)
    Returns (inserted, updated, deleted) counts.
    """

    # --- Validation: required (NOT NULL) columns must not be blank ---
    # The | operator means element-wise OR on pandas Series.
    for col in required_cols:
        blank = edited[col].isna() | (edited[col].astype(str).str.strip() == "")
        if blank.any():
            raise ValueError(f"Column '{col}' cannot be empty.")   # stops the save

    has_by = "UPDATED_BY" in cols_present
    has_at = "UPDATED_AT" in cols_present

    # --- Work out which rows are new, kept or deleted ---
    orig_ids = set(original[KEY_COL].dropna().astype(int))     # IDs before editing
    new_rows = edited[edited[KEY_COL].isna()]                  # no ID yet -> new
    kept = edited[edited[KEY_COL].notna()]                     # existing rows
    deleted_ids = orig_ids - set(kept[KEY_COL].astype(int))    # set difference
    orig_by_id = original.set_index(KEY_COL)                   # look up old rows by ID

    inserted = updated = deleted = 0
    who = sql_lit(user)        # the user name, as a quoted SQL literal

    # --- INSERT new rows ---
    # ID is left out: AUTOINCREMENT fills it in.
    # ', '.join(list) glues the items together with commas.
    for _, row in new_rows.iterrows():          # "_" = the index, not needed
        cols = list(editable_cols)
        vals = [sql_lit(row[c]) for c in editable_cols]
        if has_by:
            cols.append("UPDATED_BY"); vals.append(who)
        if has_at:
            cols.append("UPDATED_AT"); vals.append("CURRENT_TIMESTAMP()")
        session.sql(
            f"INSERT INTO {table} ({', '.join(cols)}) VALUES ({', '.join(vals)})"
        ).collect()                              # .collect() actually runs it
        inserted += 1

    # --- UPDATE changed rows ---
    # any(...) is True if at least one column differs, so untouched rows
    # are skipped (no needless writes, and UPDATED_BY stays accurate).
    for _, row in kept.iterrows():
        rid = int(row[KEY_COL])
        if rid not in orig_by_id.index:
            continue
        old = orig_by_id.loc[rid]                # the row as it was before editing
        if any(values_differ(row[c], old[c]) for c in editable_cols):
            parts = [f"{c} = {sql_lit(row[c])}" for c in editable_cols]
            if has_by:
                parts.append(f"UPDATED_BY = {who}")
            if has_at:
                parts.append("UPDATED_AT = CURRENT_TIMESTAMP()")
            session.sql(
                f"UPDATE {table} SET {', '.join(parts)} WHERE {KEY_COL} = {rid}"
            ).collect()
            updated += 1

    # --- DELETE removed rows ---
    for rid in deleted_ids:
        session.sql(f"DELETE FROM {table} WHERE {KEY_COL} = {int(rid)}").collect()
        deleted += 1

    return inserted, updated, deleted


# =====================================================================
# 5. THE PAGE - runs top to bottom on every rerun
# =====================================================================

# --- Who is here, and what may they do? ---
user = get_viewer_name()
access = get_access_level(user)

st.title("Table Editor")                                    # big heading
st.caption(f"User: **{user or 'unknown'}**  |  Access: **{access}**")   # small grey text

if access == "NONE":
    st.error("You do not have APP_EDITOR or APP_VIEWER access. Ask the admin.")
    st.stop()          # st.stop() ends this run here; nothing below is drawn

# --- Three dropdowns side by side ---
# st.columns(3) returns 3 layout columns; widgets placed on them appear
# next to each other. st.selectbox returns the value the user picked.
c_db, c_sc, c_tb = st.columns(3)
db = c_db.selectbox("Database", DATABASES)

schemas = list_schemas(db)
if not schemas:
    st.warning(f"No schemas found in {db}.")
    st.stop()
schema = c_sc.selectbox("Schema", schemas)

tables = list_tables(db, schema)
if not tables:
    st.warning(f"No tables found in {db}.{schema}.")
    st.stop()
table_name = c_tb.selectbox("Table", tables)

table = f"{db}.{schema}.{table_name}"        # fully qualified name: DB.SCHEMA.TABLE
st.caption(f"Selected: `{table}`")

# --- Read the column details and the data ---
meta = table_columns(table)
cols_present = list(meta["COLUMN_NAME"])
has_key = KEY_COL in cols_present
df = load_data(table, has_key)

# --- VIEWER: read-only grid, then stop ---
if access == "VIEWER":
    st.info("Read-only view.")
    st.dataframe(df, use_container_width=True, hide_index=True)   # read-only table widget
    st.stop()

# --- EDITOR from here on ---
if not has_key:
    # Without an ID we can't tell rows apart, so editing would be unsafe.
    st.warning(f"Table has no '{KEY_COL}' column, so it is shown read-only.")
    st.dataframe(df, use_container_width=True, hide_index=True)
    st.stop()

# Which columns may users edit, and which are required?
readonly_cols = [KEY_COL] + [c for c in AUDIT_COLS if c in cols_present]
editable_cols = [c for c in cols_present if c not in readonly_cols]
# Pandas filtering: rows where IS_NULLABLE is "NO" AND the column is editable.
# & = element-wise AND.  .isin(list) = "value is in this list".
required_cols = list(
    meta[(meta["IS_NULLABLE"] == "NO") & (meta["COLUMN_NAME"].isin(editable_cols))]["COLUMN_NAME"]
)

# --- session_state: values that survive reruns ---
# editor_version: bumping it gives the grid a NEW key, which forces
#                 Streamlit to throw away old edits and show fresh data.
# last_msg:       the "Saved: ..." message. It is stored before st.rerun()
#                 and shown once after it (.pop reads it AND removes it).
if "editor_version" not in st.session_state:
    st.session_state.editor_version = 0
if st.session_state.get("last_msg"):
    st.success(st.session_state.pop("last_msg"))

st.info("Edit cells, add rows at the bottom, or select rows and delete. Then click **Save changes**.")

# --- The editable grid ---
# st.data_editor shows the DataFrame like a spreadsheet and RETURNS the
# edited copy. Nothing is written to Snowflake until Save is clicked.
#   key          = unique widget id (includes the table name and version)
#   num_rows     = "dynamic" lets users add and delete rows
#   disabled     = columns users can't type into
#   hide_index   = hide pandas' 0,1,2... row numbers
edited = data_editor(
    df,
    key=f"editor_{table}_{st.session_state.editor_version}",
    num_rows="dynamic",
    use_container_width=True,
    hide_index=True,
    disabled=readonly_cols,
)

# --- Buttons ---
# st.button returns True only during the rerun caused by clicking it.
# st.columns([1, 6]) = two columns with widths in a 1:6 ratio.
col1, col2 = st.columns([1, 6])

if col1.button("Save changes", type="primary"):   # "primary" = highlighted button
    try:
        ins, upd, dele = save_changes(
            table, df, edited, editable_cols, required_cols, cols_present, user
        )
        st.session_state.editor_version += 1       # reset the grid to fresh data
        st.session_state.last_msg = f"Saved: {ins} inserted, {upd} updated, {dele} deleted."
        rerun()                                    # start a fresh run immediately
    except Exception as e:
        st.error(f"Save failed: {e}")              # e.g. a required column was empty

if col2.button("Discard / Refresh"):
    st.session_state.editor_version += 1           # drop unsaved edits
    rerun()
