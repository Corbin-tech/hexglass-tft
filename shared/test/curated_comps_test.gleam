import gleam/list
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
