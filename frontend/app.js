// Frontend for the Esports Tournament & Team Management System.
// Plain JavaScript; talks to the Express API with fetch().

const state = {
  meta: {},
  currentTable: 'Teams',
  rows: [],
  lookups: {},
  editingId: null,
  queries: [],
};

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

async function api(path, options = {}) {
  const res = await fetch(path, {
    headers: { 'Content-Type': 'application/json' },
    ...options,
    body: options.body ? JSON.stringify(options.body) : undefined,
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Request failed (${res.status})`);
  return data;
}

function esc(value) {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

const MONEY_COLS = /(earnings|prize|value|revenue|budget|salary|amount|price|cost|payroll|sponsorship|fee|rate)/i;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$/;

function formatValue(col, value) {
  if (value === null || value === undefined) return { html: 'NULL', cls: 'null' };
  if (typeof value === 'boolean') return { html: value ? 'Yes' : 'No', cls: '' };
  if (typeof value === 'string' && ISO_DATE.test(value)) {
    const time = value.slice(11, 16);
    return { html: time === '00:00' ? value.slice(0, 10) : `${value.slice(0, 10)} ${time}`, cls: '' };
  }
  if (typeof value === 'number') {
    if (MONEY_COLS.test(col)) {
      return { html: value.toLocaleString(undefined, { minimumFractionDigits: 0, maximumFractionDigits: 2 }), cls: 'num' };
    }
    return { html: String(value), cls: 'num' };
  }
  if (col === 'status') {
    return { html: `<span class="badge ${esc(value.split(' ')[0])}">${esc(value)}</span>`, cls: '' };
  }
  return { html: esc(value), cls: '' };
}

// rows: array of objects. options.fk: { column: { id: label } }, options.actions: true
function renderTable(rows, options = {}) {
  if (!rows || rows.length === 0) return '<p class="muted">No rows.</p>';
  const cols = Object.keys(rows[0]);
  const fk = options.fk || {};
  let html = '<div class="table-wrap"><table><thead><tr>';
  html += cols.map((c) => `<th>${esc(c)}</th>`).join('');
  if (options.actions) html += '<th></th>';
  html += '</tr></thead><tbody>';
  for (const row of rows) {
    html += '<tr>';
    for (const c of cols) {
      let v = row[c];
      if (fk[c] && v !== null && v !== undefined) {
        const label = fk[c][v];
        html += `<td>${esc(label !== undefined ? `${label} (${v})` : v)}</td>`;
        continue;
      }
      const f = formatValue(c, v);
      html += `<td class="${f.cls}">${f.html}</td>`;
    }
    if (options.actions) {
      const id = row[options.pk];
      html += `<td><div class="row-actions">
        <button class="btn small" data-edit="${esc(id)}">Edit</button>
        <button class="btn small danger" data-delete="${esc(id)}">Delete</button>
      </div></td>`;
    }
    html += '</tr>';
  }
  html += '</tbody></table></div>';
  return html;
}

function money(n) {
  return Number(n || 0).toLocaleString(undefined, { maximumFractionDigits: 0 });
}

let toastTimer;
function toast(message, isError = false) {
  const el = document.getElementById('toast');
  el.textContent = message;
  el.className = `toast show${isError ? ' err' : ''}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { el.className = 'toast'; }, isError ? 6000 : 3000);
}

function highlightSql(sql) {
  const keywords = ['SELECT', 'FROM', 'WHERE', 'INNER JOIN', 'LEFT JOIN', 'RIGHT JOIN', 'FULL OUTER JOIN', 'JOIN',
    'ON', 'AND', 'OR', 'GROUP BY', 'ORDER BY', 'HAVING', 'AS', 'COUNT', 'SUM', 'AVG', 'MAX', 'MIN', 'CASE', 'WHEN',
    'THEN', 'ELSE', 'END', 'IS NULL', 'IS NOT NULL', 'NOT', 'IN', 'DESC', 'ASC', 'CONCAT', 'EXEC', 'TOP', 'NULL'];
  const pattern = new RegExp(`\\b(${keywords.map((k) => k.replace(' ', '\\s+')).join('|')})\\b`, 'g');
  return esc(sql).replace(pattern, '<span class="kw">$1</span>');
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

function showPage(page) {
  document.querySelectorAll('.page').forEach((p) => p.classList.toggle('active', p.id === `page-${page}`));
  document.querySelectorAll('nav a').forEach((a) => a.classList.toggle('active', a.dataset.page === page));
  if (page === 'dashboard') loadDashboard();
  if (page === 'data') loadTable(state.currentTable);
  if (page === 'showcase') loadQueryList();
  if (page === 'transfers') loadTransfers();
}

window.addEventListener('hashchange', () => showPage(location.hash.slice(1) || 'dashboard'));

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

async function loadDashboard() {
  try {
    const d = await api('/api/dashboard');
    const t = d.totals;
    const tiles = [
      ['Active teams', t.active_teams],
      ['Players', `${t.players} <span class="muted" style="font-size:13px">(${t.free_agents} free agents)</span>`],
      ['Tournaments', t.tournaments],
      ['Matches played', t.matches],
      ['Total prize pool', money(t.total_prize_pool), true],
      ['Active sponsorship', money(t.active_sponsorship), true],
      ['Merch revenue', money(t.merch_revenue), true],
      ['Avg prize per event', money(t.total_prize_pool / (t.tournaments || 1)), true],
    ];
    document.getElementById('kpis').innerHTML = tiles.map(([label, value, isMoney]) => `
      <div class="kpi"><div class="label">${label}</div><div class="value ${isMoney ? 'money' : ''}">${value}</div></div>
    `).join('');
    document.getElementById('dash-leaderboard').innerHTML = renderTable(d.leaderboard);
    document.getElementById('dash-upcoming').innerHTML = renderTable(d.upcoming);
    document.getElementById('dash-matches').innerHTML = renderTable(d.recentMatches);
    document.getElementById('dash-financials').innerHTML = renderTable(d.financials);
  } catch (err) {
    document.getElementById('kpis').innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
  }
}

// ---------------------------------------------------------------------------
// Manage data
// ---------------------------------------------------------------------------

async function loadLookup(table, force = false) {
  if (!force && state.lookups[table]) return state.lookups[table];
  const rows = await api(`/api/lookup/${table}`);
  state.lookups[table] = rows;
  return rows;
}

function lookupMap(table) {
  const map = {};
  for (const r of state.lookups[table] || []) map[r.id] = r.label;
  return map;
}

function renderTabs() {
  document.getElementById('table-tabs').innerHTML = Object.keys(state.meta).map((name) =>
    `<button class="tab ${name === state.currentTable ? 'active' : ''}" data-table="${name}">${name}</button>`
  ).join('');
}

async function loadTable(name) {
  state.currentTable = name;
  renderTabs();
  const def = state.meta[name];
  const view = document.getElementById('table-view');
  view.innerHTML = '<p class="muted">Loading...</p>';
  try {
    const refs = [...new Set(def.columns.filter((c) => c.type === 'fk').map((c) => c.ref))];
    await Promise.all(refs.map((r) => loadLookup(r, true)));
    state.rows = await api(`/api/tables/${name}`);
    drawTable();
  } catch (err) {
    view.innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
  }
}

function drawTable() {
  const def = state.meta[state.currentTable];
  const filter = document.getElementById('table-search').value.trim().toLowerCase();
  const fk = {};
  for (const c of def.columns) if (c.type === 'fk') fk[c.name] = lookupMap(c.ref);
  const rows = filter
    ? state.rows.filter((r) => Object.values(r).some((v) => v !== null && String(v).toLowerCase().includes(filter)))
    : state.rows;
  document.getElementById('table-view').innerHTML =
    `<p class="muted">${rows.length} of ${state.rows.length} rows in <code>${state.currentTable}</code></p>` +
    renderTable(rows, { actions: true, pk: def.pk, fk });
}

function inputFor(col, value) {
  const req = col.required ? ' required' : '';
  const name = esc(col.name);
  const v = value === null || value === undefined ? '' : value;

  if (col.type === 'fk') {
    const opts = (state.lookups[col.ref] || []).map((o) =>
      `<option value="${o.id}" ${String(o.id) === String(v) ? 'selected' : ''}>${esc(o.label)}</option>`).join('');
    return `<select name="${name}"${req}><option value="">${col.required ? '-- choose --' : 'NULL'}</option>${opts}</select>`;
  }
  if (col.type === 'select') {
    const opts = col.options.map((o) =>
      `<option ${String(o) === String(v) ? 'selected' : ''}>${esc(o)}</option>`).join('');
    return `<select name="${name}"${req}>${col.required ? '' : '<option value="">(default)</option>'}${opts}</select>`;
  }
  if (col.type === 'bit') {
    return `<select name="${name}"><option value="1" ${v === true ? 'selected' : ''}>Yes</option>
            <option value="0" ${v === false ? 'selected' : ''}>No</option></select>`;
  }
  if (col.type === 'date') {
    return `<input type="date" name="${name}" value="${esc(String(v).slice(0, 10))}"${req}>`;
  }
  if (col.type === 'datetime') {
    return `<input type="datetime-local" name="${name}" value="${esc(String(v).slice(0, 16))}"${req}>`;
  }
  if (col.type === 'number') {
    return `<input type="number" step="any" name="${name}" value="${esc(v)}"${req}>`;
  }
  const max = col.maxLength ? ` maxlength="${col.maxLength}"` : '';
  return `<input type="text" name="${name}" value="${esc(v)}"${req}${max}>`;
}

async function openEditor(id = null) {
  const def = state.meta[state.currentTable];
  state.editingId = id;
  const row = id === null ? {} : state.rows.find((r) => String(r[def.pk]) === String(id)) || {};
  document.getElementById('modal-title').textContent =
    id === null ? `Add row to ${state.currentTable}` : `Edit ${state.currentTable} #${id}`;
  document.getElementById('row-form').innerHTML = def.columns.map((c) => `
    <label><span>${esc(c.name)}${c.required ? ' <span class="req">*</span>' : ''}</span>${inputFor(c, row[c.name])}</label>
  `).join('');
  document.getElementById('modal-error').textContent = '';
  document.getElementById('modal').hidden = false;
}

function closeEditor() {
  document.getElementById('modal').hidden = true;
}

async function saveRow() {
  const form = document.getElementById('row-form');
  if (!form.reportValidity()) return;
  const body = Object.fromEntries(new FormData(form).entries());
  const table = state.currentTable;
  try {
    if (state.editingId === null) {
      const r = await api(`/api/tables/${table}`, { method: 'POST', body });
      toast(`Inserted row #${r.id} into ${table}`);
    } else {
      await api(`/api/tables/${table}/${state.editingId}`, { method: 'PUT', body });
      toast(`Updated ${table} #${state.editingId}`);
    }
    closeEditor();
    delete state.lookups[table];
    loadTable(table);
  } catch (err) {
    document.getElementById('modal-error').textContent = err.message;
  }
}

async function deleteRow(id) {
  const table = state.currentTable;
  if (!window.confirm(`Delete ${table} #${id}?`)) return;
  try {
    await api(`/api/tables/${table}/${id}`, { method: 'DELETE' });
    toast(`Deleted ${table} #${id}`);
    delete state.lookups[table];
    loadTable(table);
  } catch (err) {
    toast(err.message, true);
  }
}

document.getElementById('table-tabs').addEventListener('click', (e) => {
  const t = e.target.closest('[data-table]');
  if (t) {
    document.getElementById('table-search').value = '';
    loadTable(t.dataset.table);
  }
});
document.getElementById('table-view').addEventListener('click', (e) => {
  const edit = e.target.closest('[data-edit]');
  const del = e.target.closest('[data-delete]');
  if (edit) openEditor(edit.dataset.edit);
  if (del) deleteRow(del.dataset.delete);
});
document.getElementById('table-search').addEventListener('input', drawTable);
document.getElementById('btn-add').addEventListener('click', () => openEditor(null));
document.getElementById('modal-close').addEventListener('click', closeEditor);
document.getElementById('modal-cancel').addEventListener('click', closeEditor);
document.getElementById('modal-save').addEventListener('click', saveRow);
document.getElementById('modal').addEventListener('click', (e) => { if (e.target.id === 'modal') closeEditor(); });

// ---------------------------------------------------------------------------
// SQL showcase
// ---------------------------------------------------------------------------

async function loadQueryList() {
  if (state.queries.length === 0) {
    try {
      state.queries = await api('/api/queries');
    } catch (err) {
      document.getElementById('query-list').innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
      return;
    }
  }
  const groups = {};
  for (const q of state.queries) (groups[q.group] = groups[q.group] || []).push(q);
  document.getElementById('query-list').innerHTML = Object.entries(groups).map(([g, list]) =>
    `<h3>${esc(g)}</h3>` + list.map((q) => `<button class="q-item" data-q="${q.key}">${esc(q.title)}</button>`).join('')
  ).join('');
  if (!document.querySelector('.q-item.active')) runQuery(state.queries[0].key);
}

async function runQuery(key) {
  const q = state.queries.find((x) => x.key === key);
  document.querySelectorAll('.q-item').forEach((b) => b.classList.toggle('active', b.dataset.q === key));
  document.getElementById('q-title').textContent = q.title;
  document.getElementById('q-desc').textContent = q.description;
  document.getElementById('q-sql').innerHTML = highlightSql(q.sql);
  const out = document.getElementById('q-result');
  out.innerHTML = '<p class="muted">Running...</p>';
  try {
    const r = await api(`/api/queries/${key}`);
    out.innerHTML = `<p class="muted">${r.rows.length} rows</p>` + renderTable(r.rows);
  } catch (err) {
    out.innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
  }
}

document.getElementById('query-list').addEventListener('click', (e) => {
  const b = e.target.closest('[data-q]');
  if (b) runQuery(b.dataset.q);
});

// ---------------------------------------------------------------------------
// Transfers and standings
// ---------------------------------------------------------------------------

async function loadTransfers() {
  try {
    const [players, teams, tournaments] = await Promise.all([
      loadLookup('Players', true), loadLookup('Teams', true), loadLookup('Tournaments', true),
    ]);
    const opt = (list) => list.map((o) => `<option value="${o.id}">${esc(o.label)}</option>`).join('');
    document.getElementById('tr-player').innerHTML = opt(players);
    document.getElementById('tr-team').innerHTML = opt(teams);
    const st = document.getElementById('st-tournament');
    const keep = st.value;
    st.innerHTML = opt([...tournaments].sort((a, b) => a.id - b.id));
    if (keep) st.value = keep;
    loadStandings();
    const m = await api('/api/queries/vw-mentorship');
    document.getElementById('mentorship').innerHTML = renderTable(m.rows);
  } catch (err) {
    document.getElementById('transfer-result').innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
  }
}

async function loadStandings() {
  const id = document.getElementById('st-tournament').value;
  if (!id) return;
  document.getElementById('st-id').textContent = id;
  try {
    const rows = await api(`/api/standings/${id}`);
    document.getElementById('standings').innerHTML = rows.length
      ? renderTable(rows)
      : '<p class="muted">No matches recorded for this tournament yet.</p>';
  } catch (err) {
    document.getElementById('standings').innerHTML = `<div class="result-msg err">${esc(err.message)}</div>`;
  }
}

document.getElementById('st-tournament').addEventListener('change', loadStandings);

document.getElementById('transfer-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  const body = Object.fromEntries(new FormData(e.target).entries());
  const out = document.getElementById('transfer-result');
  try {
    const r = await api('/api/transfer', { method: 'POST', body });
    out.innerHTML = `<div class="result-msg ok">Transfer committed: ${esc(r.gamer_tag)} now plays for
      ${esc(r.new_team)}${r.captain ? `, captain ${esc(r.captain)}` : ' (no captain on this team yet)'}.</div>`;
    loadTransfers();
  } catch (err) {
    out.innerHTML = `<div class="result-msg err">Rolled back: ${esc(err.message)}</div>`;
  }
});

// ---------------------------------------------------------------------------
// Start
// ---------------------------------------------------------------------------

async function init() {
  const conn = document.getElementById('conn');
  try {
    const h = await api('/api/health');
    conn.className = 'conn ok';
    conn.textContent = `Connected to ${h.database_name} as ${h.login_name}`;
  } catch (err) {
    conn.className = 'conn bad';
    conn.textContent = `Database not reachable: ${err.message}`;
  }
  try {
    state.meta = await api('/api/meta');
  } catch (err) {
    toast(err.message, true);
  }
  showPage(location.hash.slice(1) || 'dashboard');
}

init();
