require('dotenv').config();

const useWindowsAuth = (process.env.DB_AUTH || 'sql').toLowerCase() === 'windows';
const sql = useWindowsAuth ? require('mssql/msnodesqlv8') : require('mssql');

function buildConfig() {
  const server = process.env.DB_SERVER || 'localhost';
  const instance = process.env.DB_INSTANCE || '';
  const database = process.env.DB_NAME || 'EsportsDB';

  if (useWindowsAuth) {
    const host = instance ? `${server}\\${instance}` : server;
    const driver = process.env.DB_ODBC_DRIVER || 'ODBC Driver 17 for SQL Server';
    return {
      connectionString:
        `Driver={${driver}};Server=${host};Database=${database};` +
        'Trusted_Connection=yes;TrustServerCertificate=yes;',
      pool: { max: 10, min: 0, idleTimeoutMillis: 30000 },
    };
  }

  const options = { encrypt: false, trustServerCertificate: true };
  if (instance) options.instanceName = instance;

  return {
    server,
    port: instance ? undefined : Number(process.env.DB_PORT || 1433),
    database,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    options,
    pool: { max: 10, min: 0, idleTimeoutMillis: 30000 },
  };
}

let poolPromise = null;

function getPool() {
  if (!poolPromise) {
    poolPromise = new sql.ConnectionPool(buildConfig())
      .connect()
      .then((pool) => {
        console.log(`Connected to SQL Server database "${process.env.DB_NAME || 'EsportsDB'}"`);
        return pool;
      })
      .catch((err) => {
        poolPromise = null;
        throw err;
      });
  }
  return poolPromise;
}

// Runs a query with named parameters: query('SELECT * FROM Teams WHERE team_id = @id', { id: 1 })
async function query(text, params = {}) {
  const pool = await getPool();
  const request = pool.request();
  for (const [name, value] of Object.entries(params)) {
    request.input(name, value);
  }
  return request.query(text);
}

// SQL Server often sends several messages for one failure (for example a trigger's
// RAISERROR followed by "the transaction ended in the trigger"). The first one is
// the useful one.
function sqlErrorMessage(err) {
  const first = Array.isArray(err.precedingErrors) && err.precedingErrors.length > 0
    ? err.precedingErrors[0]
    : err;
  const message = first.message || err.message;

  // 547 = foreign key or check constraint. Make the foreign key case readable.
  if (first.number === 547 && /REFERENCE constraint/.test(message)) {
    const table = (message.match(/table "dbo\.([^"]+)"/) || [])[1];
    if (/DELETE/.test(message)) {
      return `Cannot delete this row because rows in ${table || 'another table'} still refer to it. ` +
             `(${message})`;
    }
  }
  return message;
}

module.exports = { sql, getPool, query, sqlErrorMessage };
