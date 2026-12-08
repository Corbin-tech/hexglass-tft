import gleam/list
import gleam/string
import gleeunit/should
import hexglass/collab_solver
import hexglass/set19_catalog

fn find_tempo(
  comps: List(collab_solver.CustomCollabComp),
) -> collab_solver.CustomCollabComp {
  let assert Ok(found) =
    list.find(comps, fn(c) { string.starts_with(c.id, "collab_tempo_") })
  found
}

fn find_sona_cap(
  comps: List(collab_solver.CustomCollabComp),
) -> collab_solver.CustomCollabComp {
  let assert Ok(found) =
    list.find(comps, fn(c) { string.starts_with(c.id, "collab_sona_cap_") })
  found
}

pub fn collab_solver_requires_at_least_three_units_test() {
  collab_solver.build_custom_comps([]) |> should.equal([])
  collab_solver.build_custom_comps(["TFT19_Ahri"]) |> should.equal([])
  collab_solver.build_custom_comps(["TFT19_Ahri", "TFT19_Neeko"])
  |> should.equal([])
}

pub fn collab_solver_builds_balanced_tempo_and_sona_capstone_comps_test() {
  let comps =
    collab_solver.build_custom_comps([
      "TFT19_Ahri",
      "TFT19_Neeko",
      "TFT19_Ezreal",
    ])

  // Low-cost carries (Neeko 1g + Ezreal 2g) unlock Reroll + Fast 8 Tempo + Fast 10 Sona
  list.length(comps) |> should.equal(3)
  let tempo = find_tempo(comps)
  let sona_cap = find_sona_cap(comps)

  list.length(tempo.collab_units) |> should.equal(3)
  list.length(tempo.support_units) |> should.equal(5)
  { list.length(tempo.carry_bis) == 3 } |> should.be_true

  let tempo_all = list.append(tempo.collab_units, tempo.support_units)
  let tempo_frontline =
    list.count(tempo_all, fn(u) { u.role == collab_solver.Frontline })
  let tempo_damage =
    list.count(tempo_all, fn(u) {
      u.role == collab_solver.ApCarry || u.role == collab_solver.AdCarry
    })
  { tempo_frontline >= 3 } |> should.be_true
  { tempo_damage >= 2 } |> should.be_true

  // Level 10 Sona Capstone enforces >= 4 frontline and >= 3 damage (incl. Sona)
  sona_cap.primary_carry_id |> should.equal("TFT19_Sona")
  let cap_all = list.append(sona_cap.collab_units, sona_cap.support_units)
  list.length(cap_all) |> should.equal(10)
  let cap_frontline =
    list.count(cap_all, fn(u) { u.role == collab_solver.Frontline })
  let cap_damage =
    list.count(cap_all, fn(u) {
      u.role == collab_solver.ApCarry || u.role == collab_solver.AdCarry
    })
  { cap_frontline >= 4 } |> should.be_true
  { cap_damage >= 3 } |> should.be_true
  list.any(sona_cap.support_units, fn(u) { u.unit_id == "TFT19_Sona" })
  |> should.be_true
  string.contains(sona_cap.sona_unlock_note, "Producer features")
  |> should.be_true
}

pub fn collab_solver_enforces_role_balance_on_all_tank_or_all_carry_inputs_test() {
  // All-tank Collab input must still produce >= 2 damage carries on Level 8
  let tank_comps =
    collab_solver.build_custom_comps([
      "TFT19_Leona",
      "TFT19_Elise",
      "TFT19_Taric",
    ])
  let tank_tempo = find_tempo(tank_comps)
  let tank_board =
    list.append(tank_tempo.collab_units, tank_tempo.support_units)
  let tank_board_dmg =
    list.count(tank_board, fn(u) {
      u.role == collab_solver.ApCarry || u.role == collab_solver.AdCarry
    })
  { tank_board_dmg >= 2 } |> should.be_true

  // All-carry Collab input must still produce >= 3 frontline on Level 8
  let carry_comps =
    collab_solver.build_custom_comps([
      "TFT19_Ahri",
      "TFT19_Ezreal",
      "TFT19_Jinx",
    ])
  let carry_tempo = find_tempo(carry_comps)
  let carry_board =
    list.append(carry_tempo.collab_units, carry_tempo.support_units)
  let carry_board_fl =
    list.count(carry_board, fn(u) { u.role == collab_solver.Frontline })
  { carry_board_fl >= 3 } |> should.be_true
}

pub fn collab_solver_prunes_four_or_six_units_to_minimal_breakpoint_core_test() {
  let four_ids = [
    "TFT19_Ahri",
    "TFT19_Neeko",
    "TFT19_Leona",
    "TFT19_Gnar",
  ]
  let tempo4 = find_tempo(collab_solver.build_custom_comps(four_ids))
  // 4 selected must prune to best 3-unit core (never forcing a dead 4th Collab slot)
  list.length(tempo4.collab_units) |> should.equal(3)

  let six_ids = [
    "TFT19_Ahri",
    "TFT19_Neeko",
    "TFT19_Leona",
    "TFT19_Gnar",
    "TFT19_Amumu",
    "TFT19_Ezreal",
  ]
  let tempo6 = find_tempo(collab_solver.build_custom_comps(six_ids))
  let chosen6 = list.length(tempo6.collab_units)
  { chosen6 == 3 || chosen6 == 5 } |> should.be_true
}

pub fn collab_solver_supports_forced_sona_producer_trait_and_viability_test() {
  let comps =
    collab_solver.build_custom_comps_with_sona(
      ["TFT19_Ahri", "TFT19_Neeko", "TFT19_Ezreal"],
      "Hyperpop",
    )
  let sona_cap = find_sona_cap(comps)
  string.contains(sona_cap.name, "Hyperpop Sona") |> should.be_true
  sona_cap.carry_bis
  |> should.equal(["Blue Buff", "Adaptive Helm", "Jeweled Gauntlet"])

  let low_viability = collab_solver.evaluate_collab_viability(["TFT19_Ahri"])
  low_viability.grade |> should.equal("D")

  let strong_viability =
    collab_solver.evaluate_collab_viability([
      "TFT19_Lillia",
      "TFT19_Neeko",
      "TFT19_Ahri",
      "TFT19_Leona",
      "TFT19_Gragas",
    ])
  { strong_viability.grade == "S" || strong_viability.grade == "A" }
  |> should.be_true
}

/// The comps BiS lookup drops a name that is not in the item catalog. A
/// typo would then shorten a carry's items with no error.
pub fn every_collab_bis_item_is_in_the_set19_catalog_test() {
  let names = list.map(set19_catalog.all_set19_items(), fn(i) { i.name })
  [
    #("Sona", collab_solver.sona_bis),
    ..list.map(collab_solver.set19_collab_pool(), fn(u) {
      #(u.unit_id, u.bis_items)
    })
  ]
  |> list.each(fn(entry) {
    let #(unit, items) = entry
    #(unit, list.filter(items, fn(n) { !list.contains(names, n) }))
    |> should.equal(#(unit, []))
  })
}
