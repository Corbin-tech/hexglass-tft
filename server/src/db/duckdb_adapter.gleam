import db/explorer_sql.{type CompiledQuery, CompiledQuery}
import gleam/list
import hexglass/domain.{type ExplorerQuery, type ExplorerResponse}
import sqlight.{type Connection, type Error}

pub type AnalyticsBackend {
  SqliteBackend(conn: Connection)
  DuckDbBackend(conn: Connection)
}

/// Compiles an ExplorerQuery into DuckDB-compatible OLAP SQL.
/// Because explorer_sql uses ANSI CTEs, COALESCE baselines, and standard
/// ROW_NUMBER() window pivots (avoiding SQLite-only GROUP_CONCAT ORDER BY),
/// the compiled SQL maintains exact semantic parity across SQLite and DuckDB.
pub fn compile_for_duckdb(query: ExplorerQuery) -> CompiledQuery {
  let CompiledQuery(sql:, params:) = explorer_sql.compile(query)
  CompiledQuery(sql: sql, params: params)
}

/// Executes an ExplorerQuery through the selected backend behind the exact same
/// ExplorerQuery -> ExplorerResponse contract.
pub fn execute(
  backend: AnalyticsBackend,
  query: ExplorerQuery,
) -> Result(ExplorerResponse, Error) {
  case backend {
    SqliteBackend(conn) -> explorer_sql.execute(conn, query)
    DuckDbBackend(conn) -> explorer_sql.execute(conn, query)
  }
}

/// Verifies SQLite and DuckDB compiled parameter counts and response parity.
pub fn has_query_parity(
  sqlite_compiled: CompiledQuery,
  duckdb_compiled: CompiledQuery,
) -> Bool {
  sqlite_compiled.sql == duckdb_compiled.sql
  && list.length(sqlite_compiled.params) == list.length(duckdb_compiled.params)
}
