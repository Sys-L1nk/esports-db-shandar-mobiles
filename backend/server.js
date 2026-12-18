const path = require('path');
const express = require('express');
const { query, getPool, sqlErrorMessage } = require('./db');
const tables = require('./tables');
const queries = require('./queries');

const app = express();
app.use(express.json());
app.use(express.static(path.join(__dirname, '..', 'frontend')));

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function getTable(name) {
  const def = tables[name];
  if (!def) {
    const err = new Error(`Unknown table "${name}"`);
    err.status = 404;
    throw err;
  }
  return def;
}

// Keeps only known columns from the request body and turns '' into NULL.
function pickValues(def, body) {
  const values = {};
  for (const col of def.columns) {
    if (!(col.name in body)) continue;
    let v = body[col.name];
    if (v === '' || v === undefined) v = null;
    if (v !== null && (col.type === 'number' || col.type === 'fk')) v = Number(v);
    if (v !== null && col.type === 'select' && col.name === 'best_of') v = Number(v);
    if (v !== null && col.type === 'date') v = String(v).slice(0, 10);
    if (v !== null && col.type === 'datetime') {
      v = String(v).replace('T', ' ').slice(0, 19);
      if (v.length === 16) v += ':00';
    }
    if (v !== null && col.type === 'bit') v = v === true || v === 1 || v === '1' || v === 'true';
    values[col.name] = v;
  }
  return values;
}

// Labels used for foreign key dropdowns in the frontend
const lookupSql = {
  Matches: `SELECT m.match_id AS id,
                   CONCAT('#', m.match_id, ' ', t1.team_tag, ' vs ', t2.team_tag, ' (', tr.tournament_name, ', ', m.stage, ')') AS label
            FROM Matches m
            JOIN Teams t1 ON t1.team_id = m.team1_id
            JOIN Teams t2 ON t2.team_id = m.team2_id
            JOIN Tournaments tr ON tr.tournament_id = m.tournament_id
            ORDER BY m.match_id`,
  Sponsorship_Contracts: `SELECT sc.contract_id AS id, CONCAT('#', sc.contract_id, ' ', s.sponsor_name) AS label
            FROM Sponsorship_Contracts sc JOIN Sponsors s ON s.sponsor_id = sc.sponsor_id`,
  Match_Stats: `SELECT stat_id AS id, CONCAT('#', stat_id) AS label FROM Match_Stats`,
};

// ---------------------------------------------------------------------------
// Meta and health
// ---------------------------------------------------------------------------

app.get('/api/health', async (req, res) => {
  const r = await query('SELECT DB_NAME() AS database_name, SUSER_SNAME() AS login_name, @@VERSION AS version');
  res.json(r.recordset[0]);
});

app.get('/api/meta', (req, res) => {
  res.json(tables);
});

app.get('/api/lookup/:table', async (req, res) => {
  const name = req.params.table;
  const def = getTable(name);
  const text = lookupSql[name] ||
    `SELECT [${def.pk}] AS id, CAST([${def.label}] AS VARCHAR(200)) AS label FROM [${name}] ORDER BY label`;
  const r = await query(text);
  res.json(r.recordset);
});

// ---------------------------------------------------------------------------
// Generic CRUD for the 10 tables
// ---------------------------------------------------------------------------

app.get('/api/tables/:table', async (req, res) => {
  const name = req.params.table;
  const def = getTable(name);
  const r = await query(`SELECT * FROM [${name}] ORDER BY [${def.order}]`);
  res.json(r.recordset);
});

app.post('/api/tables/:table', async (req, res) => {
  const name = req.params.table;
  const def = getTable(name);
  const values = pickValues(def, req.body || {});
  // Leave out empty fields so the column DEFAULT (or NULL) applies.
  for (const k of Object.keys(values)) if (values[k] === null) delete values[k];
  const cols = Object.keys(values);
  if (cols.length === 0) return res.status(400).json({ error: 'No values given.' });

  // SCOPE_IDENTITY() instead of OUTPUT, because OUTPUT without INTO is not
  // allowed on tables that have triggers (Players has one).
  const text = `INSERT INTO [${name}] (${cols.map((c) => `[${c}]`).join(', ')})
                VALUES (${cols.map((c) => `@${c}`).join(', ')});
                SELECT CAST(SCOPE_IDENTITY() AS INT) AS id;`;
  const r = await query(text, values);
  res.status(201).json({ id: r.recordset[0].id });
});

app.put('/api/tables/:table/:id', async (req, res) => {
  const name = req.params.table;
  const def = getTable(name);
  const values = pickValues(def, req.body || {});
  const cols = Object.keys(values);
  if (cols.length === 0) return res.status(400).json({ error: 'No values given.' });

  const text = `UPDATE [${name}] SET ${cols.map((c) => `[${c}] = @${c}`).join(', ')}
                WHERE [${def.pk}] = @__id`;
  const r = await query(text, { ...values, __id: Number(req.params.id) });
  if (r.rowsAffected[0] === 0) return res.status(404).json({ error: 'Row not found.' });
  res.json({ updated: r.rowsAffected[0] });
});

app.delete('/api/tables/:table/:id', async (req, res) => {
  const name = req.params.table;
  const def = getTable(name);
  const r = await query(`DELETE FROM [${name}] WHERE [${def.pk}] = @id`, { id: Number(req.params.id) });
  if (r.rowsAffected[0] === 0) return res.status(404).json({ error: 'Row not found.' });
  res.json({ deleted: r.rowsAffected[0] });
});

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

app.get('/api/dashboard', async (req, res) => {
  const pool = await getPool();
  const r = await pool.request().query(`
    SELECT
      (SELECT COUNT(*) FROM Teams WHERE is_active = 1)              AS active_teams,
      (SELECT COUNT(*) FROM Players)                                AS players,
      (SELECT COUNT(*) FROM Players WHERE team_id IS NULL)          AS free_agents,
      (SELECT COUNT(*) FROM Tournaments)                            AS tournaments,
      (SELECT COUNT(*) FROM Matches)                                AS matches,
      (SELECT ISNULL(SUM(prize_pool), 0) FROM Tournaments)          AS total_prize_pool,
      (SELECT ISNULL(SUM(contract_value), 0) FROM Sponsorship_Contracts WHERE status = 'Active') AS active_sponsorship,
      (SELECT ISNULL(SUM(total_amount), 0) FROM Merchandise_Sales)  AS merch_revenue;

    SELECT TOP 5 gamer_tag, team_name, matches_played, kills, kda, mvp_awards
    FROM vw_PlayerLeaderboard ORDER BY kda DESC;

    SELECT TOP 6 tournament_name, stage, match_date, team_1, team_2, team1_score, team2_score, winner
    FROM vw_MatchResults ORDER BY match_date DESC;

    SELECT team_name, prize_earnings, active_sponsorship, merch_revenue
    FROM vw_TeamFinancials ORDER BY prize_earnings DESC;

    SELECT tournament_name, game_title, start_date, prize_pool, status
    FROM Tournaments WHERE status <> 'Completed' ORDER BY start_date;
  `);
  const [totals, leaderboard, recentMatches, financials, upcoming] = r.recordsets;
  res.json({ totals: totals[0], leaderboard, recentMatches, financials, upcoming });
});

// ---------------------------------------------------------------------------
// SQL showcase, stored procedures
// ---------------------------------------------------------------------------

app.get('/api/queries', (req, res) => {
  res.json(queries.map(({ key, group, title, description, sql }) => ({ key, group, title, description, sql })));
});

app.get('/api/queries/:key', async (req, res) => {
  const q = queries.find((x) => x.key === req.params.key);
  if (!q) return res.status(404).json({ error: 'Unknown query.' });
  const r = await query(q.sql);
  res.json({ sql: q.sql, rows: r.recordset });
});

app.get('/api/standings/:tournamentId', async (req, res) => {
  const pool = await getPool();
  const r = await pool.request()
    .input('tournament_id', Number(req.params.tournamentId))
    .execute('sp_TournamentStandings');
  res.json(r.recordset);
});

app.post('/api/transfer', async (req, res) => {
  const { player_id, new_team_id, transfer_fee } = req.body || {};
  if (!player_id || !new_team_id) {
    return res.status(400).json({ error: 'Choose a player and a team.' });
  }
  const pool = await getPool();
  const r = await pool.request()
    .input('player_id', Number(player_id))
    .input('new_team_id', Number(new_team_id))
    .input('transfer_fee', Number(transfer_fee || 0))
    .execute('sp_TransferPlayer');
  res.json(r.recordset[0] || {});
});

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

app.use('/api', (req, res) => {
  res.status(404).json({ error: 'Not found.' });
});

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  const message = sqlErrorMessage(err);
  const status = err.status || (err.number || (err.precedingErrors && err.precedingErrors.length) ? 400 : 500);
  if (status >= 500) console.error(err);
  res.status(status).json({ error: message });
});

const port = Number(process.env.PORT || 3000);
app.listen(port, () => {
  console.log(`Esports API running at http://localhost:${port}`);
  getPool().catch((err) => {
    console.error('Could not connect to SQL Server:', err.message);
    console.error('Check the values in backend/.env (see README.md).');
  });
});
