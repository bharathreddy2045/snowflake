# Snowflake Task Manager — Streamlit App (తెలుగులో పూర్తి వివరణ)

ఈ project లో ఒక **Streamlit in Snowflake** app ఉంది. దీని ద్వారా వేరే roles
(ఉదా: `APP_EDITOR`) ఉన్న వాళ్ళు Snowflake **Tasks** ని ఒక బటన్ నొక్కి
**రన్ (Execute)**, **ఆపడం (Suspend)**, **మళ్ళీ మొదలుపెట్టడం (Resume)** చేయవచ్చు.

నిన్న చేసిన **Table Editor** app లో వాడిన database, schema, warehouse, roles నే
ఇక్కడ కూడా వాడుతున్నాం. **కొత్త role గానీ, database గానీ, schema గానీ తయారు చేయలేదు.**

---

## విషయ సూచిక

1. [మనం ఏం తయారు చేస్తున్నాం?](#1-మనం-ఏం-తయారు-చేస్తున్నాం)
2. [ముఖ్యమైన పదాలు (Concepts)](#2-ముఖ్యమైన-పదాలు-concepts)
3. [Roles — ఎవరు ఏం చేస్తారు](#3-roles--ఎవరు-ఏం-చేస్తారు)
4. [ఇది ఎలా పని చేస్తుంది (Owner's Rights)](#4-ఇది-ఎలా-పని-చేస్తుంది-owners-rights)
5. [ఫైల్స్ — ప్రతి ఫైల్ ఎందుకు](#5-ఫైల్స్--ప్రతి-ఫైల్-ఎందుకు)
6. [A నుంచి Z వరకు స్టెప్స్](#6-a-నుంచి-z-వరకు-స్టెప్స్)
7. [Snowflake CLI తో deploy (snowflake.yml)](#7-snowflake-cli-తో-deploy-snowflakeyml)
8. [టెస్ట్ చేయడం](#8-టెస్ట్-చేయడం)
9. [వచ్చిన errors & పరిష్కారాలు](#9-వచ్చిన-errors--పరిష్కారాలు)
10. [Table Editor app తో పోలిక](#10-table-editor-app-తో-పోలిక)

---

## 1. మనం ఏం తయారు చేస్తున్నాం?

| వస్తువు | పేరు | ఎందుకు |
|---|---|---|
| Sample Task 1 | `TASK_DEMO_HEARTBEAT` | ఒక సింపుల్ row రాస్తుంది — task పని చేస్తుందో లేదో చూడటానికి |
| Sample Task 2 | `TASK_DEMO_TABLE_COUNT` | schema లో ఎన్ని tables ఉన్నాయో లెక్కపెట్టి రాస్తుంది |
| Sample Task 3 | `TASK_DEMO_CLEANUP` | 7 రోజుల కంటే పాత log rows ని డిలీట్ చేస్తుంది |
| Table | `TASK_DEMO_LOG` | పైన ఉన్న tasks తమ ఫలితాన్ని ఇక్కడ రాస్తాయి |
| Table | `TASK_APP_AUDIT` | app లో ఎవరు ఏ బటన్ నొక్కారో రికార్డ్ |
| Stage | `TASK_APP_STAGE` | app ఫైల్స్ పెట్టే స్థలం (SQL / CLI దారిలో మాత్రమే) |
| Streamlit app | `TASK_MANAGER_APP` (Snowsight లో: `R6OVDPAQLI8Z_C0S`) | బటన్లు ఉన్న వెబ్ పేజీ |

అన్నీ **`DB_ONE.SCHEMA_ONE`** లోనే, warehouse **`APP_WH`**.

---

## 2. ముఖ్యమైన పదాలు (Concepts)

**Task అంటే?**
ఒక SQL statement ని ఒక schedule ప్రకారం (ప్రతి గంట, ప్రతిరోజు ఉదయం 9 గంటలకు…)
ఆటోమేటిక్ గా రన్ చేసే Snowflake object. Linux లో cron job లాంటిది.

**Task స్థితులు (state):**
- `suspended` — schedule ఆగి ఉంది. కొత్తగా `CREATE TASK` చేస్తే ఎప్పుడూ ఇదే స్థితి.
- `started` — schedule ప్రకారం ఆటోమేటిక్ గా రన్ అవుతుంది.

**మూడు ముఖ్యమైన commands:**

| Command | ఏం చేస్తుంది | App లో బటన్ |
|---|---|---|
| `EXECUTE TASK <పేరు>` | schedule తో సంబంధం లేకుండా **ఇప్పుడే ఒక్కసారి** రన్ | Execute now |
| `ALTER TASK <పేరు> SUSPEND` | schedule ఆపేస్తుంది | Suspend |
| `ALTER TASK <పేరు> RESUME` | schedule మళ్ళీ మొదలు | Resume |

> `EXECUTE TASK` suspended task మీద కూడా పని చేస్తుంది. అందుకే మన sample tasks
> suspended గా ఉన్నా, బటన్ నొక్కితే రన్ అవుతాయి — అనవసరంగా credits ఖర్చు కావు.

**Schedule రాసే విధానం:**
- `'60 MINUTE'` → ప్రతి 60 నిమిషాలకు
- `'USING CRON 0 9 * * * Asia/Kolkata'` → ప్రతిరోజు ఉదయం 9:00 IST
  (క్రమం: `నిమిషం గంట తేదీ నెల వారం`)

**Streamlit in Snowflake అంటే?**
Python తో వెబ్ పేజీలు తయారు చేసే Streamlit library, Snowflake లోపలే రన్ అవుతుంది.
వేరే server, password, hosting అవసరం లేదు.

**Stage అంటే?**
Snowflake లోపల ఫైల్స్ పెట్టే ఫోల్డర్ లాంటిది. App యొక్క `.py`, `.yml` ఫైల్స్ ఇక్కడ ఉంటాయి.

---

## 3. Roles — ఎవరు ఏం చేస్తారు

| Role | పాత్ర | ఈ project లో ఏం చేస్తుంది |
|---|---|---|
| `ACCOUNTADMIN` | అకౌంట్ బాస్ | `EXECUTE TASK` privilege ఒక్కసారి ఇస్తుంది |
| `SECURITYADMIN` | grants ఇచ్చేది | schema / warehouse privileges ఇస్తుంది |
| `APP_ADMIN` | **ఓనర్** | tasks, tables, stage, Streamlit app అన్నీ దీనివే |
| `APP_EDITOR` | **యూజర్** | app ఓపెన్ చేసి 3 బటన్లు నొక్కుతుంది |
| `APP_VIEWER` | (ఈ app కి access లేదు) | Table Editor లో read-only; ఇక్కడ ఇవ్వలేదు |

---

## 4. ఇది ఎలా పని చేస్తుంది (Owner's Rights)

ఇదే ఈ project లో **అతి ముఖ్యమైన concept**.

```
  APP_EDITOR యూజర్
        │  (కేవలం USAGE ON STREAMLIT ఉంది)
        ▼
  ┌─────────────────────────────┐
  │  TASK_MANAGER_APP (Streamlit)│   ← ఓనర్ = APP_ADMIN
  │  "Execute now" బటన్          │
  └─────────────┬───────────────┘
                │  SQL రన్ అయ్యేది APP_ADMIN role తో (owner's rights)
                ▼
  EXECUTE TASK DB_ONE.SCHEMA_ONE.TASK_DEMO_HEARTBEAT
                │  (APP_ADMIN = task ఓనర్ + EXECUTE TASK privilege ఉంది)
                ▼
  TASK_DEMO_LOG లో కొత్త row ✅
```

- Streamlit in Snowflake app లోని ప్రతి SQL, **app ఓనర్ role** (`APP_ADMIN`) తో రన్ అవుతుంది.
- కాబట్టి `APP_EDITOR` కి task మీద **ఏ privilege అవసరం లేదు** — app మీద `USAGE` చాలు.
- లాభం: `APP_EDITOR` worksheet నుంచి task ని `DROP` చేయలేదు, SQL మార్చలేదు.
  App లో మనం పెట్టిన 3 బటన్లు మాత్రమే చేయగలదు. **సురక్షితం + నియంత్రణ.**
- ఇబ్బంది: Snowflake `QUERY_HISTORY` లో అన్నీ `APP_ADMIN` పేరుతో కనిపిస్తాయి.
  అందుకే మనం సొంతంగా `TASK_APP_AUDIT` టేబుల్ లో నిజమైన యూజర్ పేరు రాస్తున్నాం.

---

## 5. ఫైల్స్ — ప్రతి ఫైల్ ఎందుకు

```
snowflake-task-manager/
├── README.md                     ← ఈ ఫైల్ (తెలుగు గైడ్)
├── streamlit_app.py              ← App కోడ్ (1/3 Streamlit ఫైల్)
├── environment.yml               ← Python packages (2/3 Streamlit ఫైల్)
├── snowflake.yml                 ← CLI deploy definition (3/3 Streamlit ఫైల్)
├── config.toml.example           ← CLI connection ఉదాహరణ (password లేకుండా)
├── .gitignore                    ← రహస్య ఫైల్స్ GitHub కి వెళ్ళకుండా
└── sql/
    ├── 01_grants.sql             ← privileges (ACCOUNTADMIN / SECURITYADMIN)
    ├── 02_objects_and_tasks.sql  ← tables + 3 sample tasks (APP_ADMIN)
    ├── 03_deploy_streamlit.sql   ← stage + app + USAGE grant (APP_ADMIN)
    └── 04_test_and_cleanup.sql   ← టెస్ట్ queries + తీసేయడం
```

### Streamlit app కి కావాల్సిన 3 ఫైల్స్

| ఫైల్ | ఎందుకు | ఎక్కడ ఉండాలి |
|---|---|---|
| `streamlit_app.py` | పేజీ, బటన్లు, SQL — అసలు app | stage లో (MAIN_FILE) |
| `environment.yml` | ఏ Python packages కావాలో (streamlit వెర్షన్, pandas) | అదే stage లో, `.py` పక్కన |
| `snowflake.yml` | `snow streamlit deploy` కి — app పేరు, warehouse, ఏ ఫైల్స్ అప్లోడ్ చేయాలో | మీ కంప్యూటర్ లో, project ఫోల్డర్ లో (stage కి వెళ్ళదు) |

### `streamlit_app.py` లోపల ఏం ఉంది (క్రమంగా)

1. **సెట్టింగ్స్** — `DATABASE = "DB_ONE"`, `SCHEMA = "SCHEMA_ONE"`
2. **`get_active_session()`** — Snowflake connection (password అవసరం లేదు)
3. **`load_tasks()`** — `SHOW TASKS` తో task లిస్ట్
4. **`run_action()`** — బటన్ నొక్కితే `EXECUTE TASK` / `ALTER TASK … SUSPEND/RESUME`
5. **`audit()`** — ఎవరు నొక్కారో `TASK_APP_AUDIT` లో రాయడం
6. **`task_history()`** — `INFORMATION_SCHEMA.TASK_HISTORY` తో రన్ చరిత్ర
7. **UI** — metrics, task టేబుల్, dropdown, 3 బటన్లు, 3 tabs

ప్రతి లైన్ కి తెలుగు comments ఫైల్ లోనే ఉన్నాయి.

---

## 6. A నుంచి Z వరకు స్టెప్స్

### STEP A — Privileges ఇవ్వడం → `sql/01_grants.sql`
- Snowsight → **Projects → Worksheets → + SQL Worksheet**
- ఫైల్ కంటెంట్ పేస్ట్ చేసి **Run All** (Ctrl + Shift + Enter)
- **ఎందుకు?** `APP_ADMIN` కి task రన్ చేయడానికి `EXECUTE TASK` (అకౌంట్ లెవెల్) కావాలి.
  ఇది `ACCOUNTADMIN` మాత్రమే ఇవ్వగలదు. మిగతావి (CREATE TASK, CREATE STREAMLIT…)
  నిన్నే ఉండి ఉండవచ్చు — మళ్ళీ రన్ చేసినా ఏమీ కాదు.

### STEP B — Tables & Tasks → `sql/02_objects_and_tasks.sql`
- Role picker లో **APP_ADMIN** ఎంచుకోండి (ఫైల్ లో `USE ROLE APP_ADMIN` కూడా ఉంది)
- Run All
- చివర `SHOW TASKS` లో 3 tasks, `state = suspended` కనిపించాలి.
- **ఎందుకు APP_ADMIN?** Task తయారు చేసిన role = ఓనర్. App కూడా అదే role దే కాబట్టి
  app నుంచి ఈ tasks ని నడపగలదు.

### STEP C — Streamlit app పెట్టడం (ఒక దారి ఎంచుకోండి)

**దారి 1: Snowsight UI (మీరు చేసింది ఇదే)**
1. Role = **APP_ADMIN**
2. **Projects → Streamlit → + Streamlit App**
3. Title: `TASK_MANAGER_APP`, Location: `DB_ONE` / `SCHEMA_ONE`, Warehouse: `APP_WH`
4. Editor లో `streamlit_app.py` కంటెంట్ పేస్ట్ → **Run**
5. ఎడమ వైపు **Packages** లో `pandas` జోడించండి (ఇది environment.yml పని చేస్తుంది)

**దారి 2: Snowflake CLI** → [సెక్షన్ 7](#7-snowflake-cli-తో-deploy-snowflakeyml)

**దారి 3: SQL** → `sql/03_deploy_streamlit.sql` లో "దారి C"

### STEP D — APP_EDITOR కి access → `sql/03_deploy_streamlit.sql`
```sql
SHOW STREAMLITS IN SCHEMA DB_ONE.SCHEMA_ONE;   -- "name" column చూడండి
GRANT USAGE ON STREAMLIT DB_ONE.SCHEMA_ONE.R6OVDPAQLI8Z_C0S TO ROLE APP_EDITOR;
```
> ⚠️ Snowsight లో పెట్టిన పేరు కేవలం **title**. GRANT కి అసలు **name** కావాలి.
> (నేను మొదట `TASK_MANAGER_APP` తో grant ఇచ్చి error వచ్చింది — సెక్షన్ 9 చూడండి.)

### STEP E — APP_EDITOR గా టెస్ట్
1. Role picker → **APP_EDITOR**
2. **Projects → Streamlit → TASK_MANAGER_APP** ఓపెన్
3. Task: `TASK_DEMO_HEARTBEAT` → **Execute now**
4. 5–10 సెకన్లు ఆగి **Refresh history** → `SUCCEEDED` కనిపించాలి
5. **Task output log** tab → "Heartbeat OK" row
6. **App audit** tab → మీ యూజర్ పేరు, `EXECUTE`, `SUCCESS`

### STEP F — పని అయిపోయాక
`sql/04_test_and_cleanup.sql` భాగం 3 — అన్ని tasks suspend (credits ఆదా).

---

## 7. Snowflake CLI తో deploy (snowflake.yml)

చేత్తో కాపీ-పేస్ట్ కాకుండా, GitHub లోని ఫైల్స్ నుంచి నేరుగా deploy చేయడానికి.

```powershell
# 1) CLI install (ఒక్కసారి మాత్రమే)
pip install snowflake-cli

# 2) connection ఫైల్
#    config.toml.example ని  C:\Users\<మీ పేరు>\.snowflake\config.toml  గా కాపీ చేసి account రాయండి
snow connection test -c my_conn

# 3) ఈ repo ఫోల్డర్ లోకి వెళ్ళి deploy
cd snowflake-task-manager
snow streamlit deploy --replace -c my_conn

# 4) access ఇవ్వడం (CLI తో వచ్చే app పేరు = TASK_MANAGER_APP)
snow sql -c my_conn -q "GRANT USAGE ON STREAMLIT DB_ONE.SCHEMA_ONE.TASK_MANAGER_APP TO ROLE APP_EDITOR"
```

`snow streamlit deploy` ఏం చేస్తుంది:
1. `snowflake.yml` చదువుతుంది
2. `TASK_APP_STAGE` stage తయారు చేస్తుంది (లేకపోతే)
3. `streamlit_app.py`, `environment.yml` ని stage కి అప్లోడ్
4. `CREATE OR REPLACE STREAMLIT TASK_MANAGER_APP …` రన్

> గమనిక: ఇది Snowsight లో చేసిన `R6OVDPAQLI8Z_C0S` కి వేరుగా రెండో app తయారు చేస్తుంది.
> ఒకటే ఉంచాలంటే పాతది `DROP STREAMLIT R6OVDPAQLI8Z_C0S;` చేయండి.

---

## 8. టెస్ట్ చేయడం

| టెస్ట్ | ఎలా | ఆశించే ఫలితం |
|---|---|---|
| Task రన్ | App → Execute now | History లో `SUCCEEDED` |
| Resume | App → Resume | State = `started`, Resume బటన్ disable |
| Suspend | App → Suspend | State = `suspended` |
| Security | APP_EDITOR worksheet లో `EXECUTE TASK …` | ❌ "not authorized" — ఇదే సరైనది! |
| Audit | App → App audit tab | మీ పేరుతో ప్రతి క్లిక్ |

---

## 9. వచ్చిన errors & పరిష్కారాలు

**❌ `Streamlit 'DB_ONE.SCHEMA_ONE.TASK_MANAGER_APP' does not exist or not authorized`**
- కారణం: Snowsight లో పెట్టిన `TASK_MANAGER_APP` కేవలం title. అసలు పేరు random.
- పరిష్కారం: `SHOW STREAMLITS IN SCHEMA DB_ONE.SCHEMA_ONE;` → `name` column
  (`R6OVDPAQLI8Z_C0S`) తో GRANT ఇవ్వండి. లేదా CLI / SQL దారిలో స్పష్టమైన పేరుతో తయారు చేయండి.

**❌ `Cannot execute task, EXECUTE TASK privilege must be granted to owner role`**
- పరిష్కారం: `USE ROLE ACCOUNTADMIN; GRANT EXECUTE TASK ON ACCOUNT TO ROLE APP_ADMIN;`

**❌ App లో "No tasks found"**
- `02_objects_and_tasks.sql` రన్ చేయలేదు, లేదా వేరే role తో రన్ చేశారు.
  `SHOW TASKS` లో `owner = APP_ADMIN` ఉండాలి.

**❌ History ఖాళీగా ఉంది**
- `EXECUTE TASK` కొన్ని సెకన్లు పడుతుంది → Refresh history నొక్కండి.
- `TASK_HISTORY` గత 7 రోజులు మాత్రమే చూపిస్తుంది.

**❌ `st.rerun` error**
- పాత Streamlit వెర్షన్. `environment.yml` లో `streamlit=1.35.0` ఉండేలా చూడండి,
  లేదా Snowsight → Packages లో streamlit వెర్షన్ పెంచండి.

---

## 10. Table Editor app తో పోలిక

| | Table Editor (నిన్న) | Task Manager (ఈరోజు) |
|---|---|---|
| App పేరు | `TABLE_EDITOR_APP` | `R6OVDPAQLI8Z_C0S` / `TASK_MANAGER_APP` |
| Database / Schema | `DB_ONE.SCHEMA_ONE` | అదే |
| Warehouse | `APP_WH` | అదే |
| ఓనర్ | `APP_ADMIN` | అదే |
| APP_EDITOR | edit చేయగలదు | tasks రన్ / suspend / resume |
| APP_VIEWER | read only | access లేదు |
| కొత్త roles | లేవు | లేవు |
