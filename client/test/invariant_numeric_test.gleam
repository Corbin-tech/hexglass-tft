//// T-107: Hard Invariant #4 as a test. Every numeric table cell carries
//// `num`, and every row with n < 50 carries `hg-row--low-sample`.

import app/model as app_model
import gleam/list
import gleam/string
import gleeunit/should
import hexglass/domain.{ExplorerResponse, StatBucket}
import hexglass_client
import lustre/dev/simulate
import lustre/element

fn bucket(id: String, n: Int) -> domain.StatBucket {
  StatBucket(
    entity_id: id,
    display_name: id,
    sample_size: n,
    avg_place: 4.1,
    delta: -0.2,
    shrunk_place: 4.3,
    top4_rate: 52.0,
    win_rate: 12.5,
    pick_rate: 3.0,
    ci95: 0.4,
    worst_case: 4.5,
  )
}

fn explorer_html() -> String {
  simulate.start(hexglass_client.app(), Nil)
  |> simulate.message(app_model.SelectViewMode(app_model.ExplorerWorkspace))
  |> simulate.message(
    app_model.ExplorerLoaded(
      Ok(
        ExplorerResponse(
          baseline_games: 200,
          baseline_avg_place: 4.5,
          baseline_top4_rate: 50.0,
          baseline_win_rate: 12.5,
          rows: [bucket("low_row", 12), bucket("solid_row", 120)],
        ),
      ),
    ),
  )
  |> simulate.view
  |> element.to_string
}

fn is_numeric_text(text: String) -> Bool {
  let stripped =
    text
    |> string.replace("%", "")
    |> string.replace("+", "")
    |> string.replace("-", "")
    |> string.replace(".", "")
    |> string.trim
  stripped != ""
  && list.all(string.to_graphemes(stripped), fn(c) {
    string.contains("0123456789", c)
  })
}

pub fn numeric_table_cells_carry_num_class_test() {
  let cells =
    explorer_html()
    |> string.split("<td")
    |> list.drop(1)
  // Guard: the check below must see a real table, not pass on zero cells.
  { list.length(cells) >= 10 } |> should.be_true
  cells
  |> list.each(fn(cell) {
    let #(open_tag, rest) = case string.split_once(cell, ">") {
      Ok(pair) -> pair
      Error(_) -> #(cell, "")
    }
    let text = case string.split_once(rest, "<") {
      Ok(#(t, _)) -> t
      Error(_) -> rest
    }
    case is_numeric_text(text), string.contains(open_tag, "num") {
      True, False -> panic as { "numeric <td> without num class: " <> text }
      _, _ -> Nil
    }
  })
}

pub fn low_sample_rows_carry_invariant_class_test() {
  let rows =
    explorer_html()
    |> string.split("<tr")
    |> list.drop(1)
  let low = list.find(rows, fn(r) { string.contains(r, "low_row") })
  let solid = list.find(rows, fn(r) { string.contains(r, "solid_row") })
  let assert Ok(low_row) = low
  let assert Ok(solid_row) = solid
  string.contains(low_row, "hg-row--low-sample") |> should.be_true
  string.contains(solid_row, "hg-row--low-sample") |> should.be_false
}
