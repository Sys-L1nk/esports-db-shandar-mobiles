# Esports Tournament & Team Management System

DB Lab Project. A SQL Server database that tracks pro gaming leagues, player transfers, match stats, sponsorships and prize pools, with a small web app (Node.js + Express backend, plain HTML/CSS/JS frontend) on top of it.

The database is the main part. Everything the lab asks for is in one script, `database/EsportsDB.sql`, split into sections named REQ 1 to REQ 9.

## Folder layout

```
esports-db/
  database/
    EsportsDB.sql          main lab script (run this)
    Reset_EsportsDB.sql    only for starting over, not part of the submission
  backend/
    server.js              Express API
    db.js                  SQL Server connection (mssql package)
    tables.js              list of the 10 tables and their columns for the API
    queries.js             join, view and report queries shown in the app
    .env.example           connection settings template
  frontend/
    index.html, styles.css, app.js
```

## The 10 tables

| Table | Columns | Notes |
|---|---|---|
| Venues | 8 | arenas, studios, online server |
| Teams | 8 (+1 added in REQ 4) | 9 teams, 2 of them with no players |
| Players | 11 (+1 added in REQ 4) | `captain_id` references `Players(player_id)` for the self join |
| Referees | 8 | one referee has no matches |
| Sponsors | 7 | one sponsor has no contracts |
| Tournaments | 10 (+1 added in REQ 8) | each held at a venue |
| Matches | 11 | team1, team2 and winner all reference Teams |
| Match_Stats | 9 | kills, deaths, assists per player per match |
| Sponsorship_Contracts | 8 | sponsor to team deals |
| Merchandise_Sales | 9 | `total_amount` is a computed column |

Some rows are left unmatched on purpose (free agents, a team with no players, a venue that hosted nothing) so that LEFT, RIGHT and FULL OUTER joins return visible NULLs.

## What each section of the script covers

1. REQ 1: `CREATE DATABASE EsportsDB` and `USE EsportsDB`.
2. REQ 2: the 10 `CREATE TABLE` statements with primary keys, foreign keys, CHECK, UNIQUE and DEFAULT constraints.
3. REQ 3: `INSERT` data into every table, then a row count of each table.
4. REQ 4: `ALTER TABLE ... ADD` two columns, several `UPDATE` statements, `CREATE VIEW vw_TeamRoster`, and the DROP statements written as comments so they are not executed.
5. REQ 5: INNER JOIN, LEFT JOIN, RIGHT JOIN, SELF JOIN (rookie to captain, and teams in the same region) and FULL OUTER JOIN, two or more examples of each.
6. REQ 6: DBMS implementation. The lab sheet says this item needs more clarification, so I read it as "show the DBMS enforcing rules and running logic". It lists the constraints from the system catalog, adds a function (`fn_PlayerKDA`), a trigger (`trg_Players_CaptainSameTeam`, which blocks a captain from another team), two stored procedures (`sp_TransferPlayer` with a transaction and TRY/CATCH, and `sp_TournamentStandings`), and a transaction that is rolled back on purpose. If your teacher meant something else, this is the section to change.
7. REQ 7: DML. INSERT (single row and INSERT ... SELECT), UPDATE (plain and with a JOIN), DELETE, MERGE, and SELECT with WHERE, BETWEEN, IN, LIKE, TOP, GROUP BY, HAVING, aggregates, subqueries and CASE.
8. REQ 8: DDL. ALTER COLUMN, ADD CONSTRAINT (CHECK, DEFAULT, UNIQUE), `sp_help` and INFORMATION_SCHEMA to inspect tables. Rename, TRUNCATE and DROP are written as comments.
9. REQ 9: seven indexes (nonclustered, composite, unique, filtered, one with INCLUDE), five more views (one updatable view WITH CHECK OPTION), and DCL: two logins and users, two roles, GRANT, column-level DENY, GRANT then REVOKE, a permissions listing, and an `EXECUTE AS` test that shows the DENY working.

The script was tested end to end on SQL Server 2022 and runs without errors.

## Setup on Windows

### 1. Install what you need

- SQL Server 2019 or 2022 (Express or Developer edition is fine).
- SQL Server Management Studio (SSMS).
- Node.js 18.19 or newer, from nodejs.org.

### 2. Run the database script

1. Open SSMS and connect to your server (for SQL Server Express the server name is usually `localhost\SQLEXPRESS` or `.\SQLEXPRESS`).
2. File > Open > File, pick `database/EsportsDB.sql`.
3. Press F5. The Messages and Results tabs show the output of each section.

To run it a second time, run `database/Reset_EsportsDB.sql` first, because the main script creates the database and logins from scratch.

### 3. Let the app log in to SQL Server

The script creates a SQL login `esports_app` (password `Esports@App2025`) that the backend uses. SQL logins only work when SQL Server allows "SQL Server and Windows Authentication mode":

1. In SSMS, right click the server in Object Explorer > Properties > Security.
2. Choose "SQL Server and Windows Authentication mode" and click OK.
3. Right click the server again > Restart.

The backend talks to SQL Server over TCP, so TCP/IP has to be on:

1. Open "SQL Server Configuration Manager" (search for it in the Start menu; on some PCs it is `SQLServerManager16.msc` for 2022 or `SQLServerManager15.msc` for 2019).
2. SQL Server Network Configuration > Protocols for SQLEXPRESS (or MSSQLSERVER) > TCP/IP > Enable.
3. For a named instance like SQLEXPRESS, also start the "SQL Server Browser" service under SQL Server Services.
4. Restart the SQL Server service.

### 4. Configure and start the backend

Open a terminal (Command Prompt or PowerShell) in the `backend` folder:

```
copy .env.example .env
npm install
npm start
```

Edit `.env` before `npm start` if your server is not the default:

- Default instance (MSSQLSERVER): keep `DB_SERVER=localhost`, `DB_PORT=1433`, leave `DB_INSTANCE` empty.
- SQL Server Express: set `DB_INSTANCE=SQLEXPRESS` and leave `DB_PORT` empty.

When it works the terminal prints:

```
Esports API running at http://localhost:3000
Connected to SQL Server database "EsportsDB"
```

Open http://localhost:3000 in a browser. The bottom of the sidebar shows which database and login the app is connected as.

### Using Windows Authentication instead

If you would rather not enable SQL logins, set `DB_AUTH=windows` in `.env` and install the Windows driver package:

```
npm install msnodesqlv8
```

This needs an ODBC driver for SQL Server. "ODBC Driver 17 for SQL Server" usually comes with SSMS; if you have version 18, change `DB_ODBC_DRIVER` in `.env` to match. The app then logs in as your Windows user instead of `esports_app`.

## Using the app

- Dashboard: totals, top players by KDA, recent results, upcoming tournaments and team finances, all read from the views.
- Manage Data: a tab for each of the 10 tables. Add, edit and delete rows. Foreign keys are dropdowns. SQL Server errors are shown as they come back, so you can demo a constraint at work: try a match with the same team on both sides (CHECK constraint), a player whose captain is on another team (trigger), or deleting a team that has merchandise sales (foreign key).
- SQL Showcase: every join type, every view and a few reports. Clicking one runs it and shows the exact SQL above the result.
- Transfers & Standings: runs `sp_TransferPlayer` and `sp_TournamentStandings`, and lists captain and rookie pairs from the self join view. Try transferring a captain or moving a player to the inactive team Polar Storm to see the procedure roll back.

## Common problems

- "Login failed for user 'esports_app'": mixed mode authentication is off, or SQL Server was not restarted after turning it on.
- "Failed to connect to localhost:1433": TCP/IP is disabled, or the server is a named instance (set `DB_INSTANCE` and clear `DB_PORT`).
- "Failed to connect to localhost\SQLEXPRESS": the SQL Server Browser service is not running.
- "Cannot open database EsportsDB": the script has not been run yet.
- Port 3000 already in use: change `PORT` in `.env`.
