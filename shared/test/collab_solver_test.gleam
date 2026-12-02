import gleam/list
import gleam/string
import gleeunit/should
import hexglass/collab_solver

pub fn collab_solver_empty_selection_returns_empty_test() {
  collab_solver.build_custom_comps([]) |> should.equal([])
}

pub fn collab_solver_builds_tempo_and_sona_capstone_comps_test() {
  let comps =
    collab_solver.build_custom_comps([
      "TFT19_Ahri",
      "TFT19_Neeko",
      "TFT19_Ezreal",
    ])

  list.length(comps) |> should.equal(2)
  let assert [tempo, sona_cap] = comps

  // Ahri (4-cost AP carry) should be selected as primary tempo carry
  tempo.primary_carry_id |> should.equal("TFT19_Ahri")
  list.length(tempo.collab_units) |> should.equal(3)
  // Full Level 8 board (3 collab + 5 supports = 8 units)
  list.length(tempo.support_units) |> should.equal(5)
  { list.length(tempo.carry_bis) == 3 } |> should.be_true

  // Encore (Neeko + Ezreal) and Collab (3) should appear in active traits
  list.any(tempo.active_traits, fn(t) {
    t.trait_name == "Collab" && t.count == 3
  })
  |> should.be_true
  list.any(tempo.active_traits, fn(t) {
    t.trait_name == "Encore" && t.count >= 2
  })
  |> should.be_true

  // Second variation builds full Level 10 board (10 units) capping around 7-cost Producer Sona
  sona_cap.primary_carry_id |> should.equal("TFT19_Sona")
  { list.length(sona_cap.collab_units) + list.length(sona_cap.support_units) }
  |> should.equal(10)
  list.any(sona_cap.support_units, fn(u) { u.unit_id == "TFT19_Sona" })
  |> should.be_true
  string.contains(sona_cap.sona_unlock_note, "Producer features")
  |> should.be_true
}

pub fn collab_solver_evaluates_best_3_of_5_or_all_5_test() {
  let five_ids = [
    "TFT19_Ahri",
    "TFT19_Neeko",
    "TFT19_Leona",
    "TFT19_Gnar",
    "TFT19_Amumu",
  ]
  let comps = collab_solver.build_custom_comps(five_ids)
  let assert [tempo, sona_cap] = comps

  let chosen_count = list.length(tempo.collab_units)
  { chosen_count == 3 || chosen_count == 5 } |> should.be_true
  { list.length(tempo.collab_units) + list.length(tempo.support_units) }
  |> should.equal(8)
  { list.length(sona_cap.collab_units) + list.length(sona_cap.support_units) }
  |> should.equal(10)
}
