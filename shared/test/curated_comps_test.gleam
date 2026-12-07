import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import hexglass/collab_solver
import hexglass/curated_comps
import hexglass/set19_catalog

pub fn curated_comps_are_well_formed_test() {
  let comps = curated_comps.all()
  list.length(comps) |> should.equal(25)
  comps
  |> list.map(fn(c) { c.comp_id })
  |> list.unique
  |> list.length
  |> should.equal(25)

  let known_units =
    list.flatten([
      list.map(collab_solver.set19_collab_pool(), fn(u) { u.unit_id }),
      list.map(set19_catalog.unlockable_champions(), fn(u) { u.unit_id }),
    ])
  let known_items =
    list.map(set19_catalog.all_set19_items(), fn(i) { i.api_name })
  list.each(comps, fn(c) {
    let unit_ids = list.map(c.units, fn(u) { u.unit_id })
    // Every core unit and the carry are on the board.
    list.all(c.core, fn(id) { list.contains(unit_ids, id) })
    |> should.be_true
    list.contains(c.core, c.primary_carry_id) |> should.be_true
    #(c.comp_id, list.any(c.traits, fn(t) { t.0 == c.primary_trait_id }))
    |> should.equal(#(c.comp_id, True))
    { list.length(c.units) >= 7 && list.length(c.units) <= 10 }
    |> should.be_true
    list.unique(unit_ids) |> list.length |> should.equal(list.length(unit_ids))
    list.each(c.units, fn(u) {
      #(c.comp_id, u.unit_id, list.contains(known_units, u.unit_id))
      |> should.equal(#(c.comp_id, u.unit_id, True))
      { list.length(u.item_ids) <= 3 } |> should.be_true
      list.each(u.item_ids, fn(item) {
        #(c.comp_id, item, list.contains(known_items, item))
        |> should.equal(#(c.comp_id, item, True))
      })
    })
    // One guide per comp, with a plan for each stage.
    c.guide.comp_id |> should.equal(c.comp_id)
    list.length(c.guide.tips) |> should.equal(4)
  })
}

pub fn unlockable_catalog_matches_current_set19_research_test() {
  let unlockables = set19_catalog.unlockable_champions()
  list.length(unlockables) |> should.equal(36)

  // The high-impact facts that previously contradicted live unlock research.
  set19_catalog.lookup_unlock_condition("Sona")
  |> should.equal(option.Some(
    "Sona (7-cost): Reach Level 10 and inspire Collab champions 20 times in player combat.",
  ))
  set19_catalog.lookup_unlock_condition("Ashe")
  |> should.equal(option.Some(
    "Ashe (2-cost): Equip 2 items on a Beach Pop champion.",
  ))
  set19_catalog.lookup_unlock_condition("Akali (TD)")
  |> should.equal(option.Some(
    "True Damage Akali (5-cost): Earn 320 True Damage Bling without K/DA Akali unlocked.",
  ))
  set19_catalog.lookup_unlock_condition("Vladimir")
  |> should.equal(option.Some(
    "Vladimir (5-cost): Reach Level 8 with only 1 champion in your front two rows.",
  ))
  set19_catalog.lookup_unlock_condition("Yasuo")
  |> should.equal(option.Some(
    "Yasuo (4-cost): Reach Level 7 and field 6 unique star levels of True Damage or Slayer champions.",
  ))
  set19_catalog.lookup_unlock_condition("Galio")
  |> should.equal(option.Some(
    "Galio (3-cost): Reach Level 7 and have 2 Bodyguard, Juggernaut or Frontman traits active.",
  ))
  set19_catalog.lookup_unlock_condition("Nasus")
  |> should.equal(option.Some(
    "Nasus (2-cost): Equip 2 items on a Classical champion.",
  ))

  // Vi and Zeri are ordinary 5-costs, not quest unlocks.
  set19_catalog.lookup_unlock_condition("Vi") |> should.equal(option.None)
  set19_catalog.lookup_unlock_condition("Zeri") |> should.equal(option.None)
}

pub fn curated_unlock_notes_cover_locked_board_units_test() {
  let unlockables = set19_catalog.unlockable_champions()
  let missing =
    list.flat_map(curated_comps.all(), fn(comp) {
      list.filter_map(comp.units, fn(unit) {
        case list.find(unlockables, fn(u) { u.unit_id == unit.unit_id }) {
          Error(Nil) -> Error(Nil)
          Ok(unlockable) -> {
            let first_name = case string.split(unlockable.name, " ") {
              [first, ..] -> first
              [] -> unlockable.name
            }
            case
              list.any(comp.guide.unlock_notes, fn(note) {
                string.contains(note, first_name)
              })
            {
              True -> Error(Nil)
              False -> Ok(#(comp.comp_id, unlockable.name))
            }
          }
        }
      })
    })
  missing |> should.equal([])
}

pub fn curated_starting_boards_do_not_require_locked_units_test() {
  list.each(curated_comps.all(), fn(comp) {
    list.each(comp.guide.starting_board, fn(unit_name) {
      #(
        comp.comp_id,
        unit_name,
        set19_catalog.lookup_unlock_condition(unit_name),
      )
      |> should.equal(#(comp.comp_id, unit_name, option.None))
    })
  })
}

pub fn curated_guides_do_not_repeat_false_unlock_dependencies_test() {
  list.each(curated_comps.all(), fn(comp) {
    let text =
      string.join(comp.guide.tips, "\n")
      <> "\n"
      <> string.join(comp.guide.unlock_notes, "\n")
    #(comp.comp_id, string.contains(text, "Ashe: becomes available after Zac"))
    |> should.equal(#(comp.comp_id, False))
    #(comp.comp_id, string.contains(text, "His unlock adds Ashe"))
    |> should.equal(#(comp.comp_id, False))
    #(comp.comp_id, string.contains(text, "inspire Collab champions 15+"))
    |> should.equal(#(comp.comp_id, False))
    #(comp.comp_id, string.contains(text, "cash out a Heartsteel streak"))
    |> should.equal(#(comp.comp_id, False))
  })
}
