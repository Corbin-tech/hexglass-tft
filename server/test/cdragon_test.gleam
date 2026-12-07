import db/migrate
import gleam/list
import gleam/option.{Some}
import gleeunit/should
import ingest/cdragon.{Gold, Prismatic, Silver}
import sqlight

const mini_json =
  "
{
  \"champions\": [
    {\"apiName\": \"TFT18_Ahri\", \"name\": \"Ahri\", \"cost\": 4, \"icon\": \"ahri.tex\"}
  ],
  \"traits\": [
    {\"apiName\": \"TFT18_Arcanist\", \"name\": \"Arcanist\", \"icon\": \"arcanist.tex\"}
  ],
  \"items\": [
    {\"apiName\": \"TFT_Item_SpearOfShojin\", \"name\": \"Spear of Shojin\", \"icon\": \"shojin.tex\"},
    {\"apiName\": \"TFT18_Augment_PandorasItems\", \"name\": \"Pandora's Items\", \"icon\": \"pandoras.tex\"},
    {\"apiName\": \"TFT18_Augment_CyberneticUplinkIII\", \"name\": \"Cybernetic Uplink III\", \"icon\": \"cu3.tex\"},
    {\"apiName\": \"TFT18_Augment_HealingOrbsII\", \"name\": \"Healing Orbs II\", \"icon\": \"ho2.tex\"},
    {\"apiName\": \"TFT18_Augment_CursedCrown\", \"name\": \"Cursed Crown\", \"icon\": \"cc.tex\"}
  ]
}
"

pub fn parse_and_fuzzy_search_test() {
  let assert Ok(catalog) = cdragon.parse_catalog_json(mini_json)
  list.length(catalog.units) |> should.equal(1)
  list.length(catalog.items) |> should.equal(1)
  list.length(catalog.augments) |> should.equal(4)

  let assert [top_pan, ..] =
    cdragon.fuzzy_search_augments(catalog.augments, "pan")
  top_pan.name |> should.equal("Pandora's Items")
  top_pan.tier |> should.equal(Silver)

  let assert [top_cu, second_cu, ..] =
    cdragon.fuzzy_search_augments(catalog.augments, "cu")
  top_cu.name |> should.equal("Cursed Crown")
  top_cu.tier |> should.equal(Prismatic)
  second_cu.name |> should.equal("Cybernetic Uplink III")
  second_cu.tier |> should.equal(Prismatic)

  let assert [top_cui, ..] =
    cdragon.fuzzy_search_augments(catalog.augments, "cui")
  top_cui.name |> should.equal("Cybernetic Uplink III")
  top_cui.tier |> should.equal(Prismatic)

  let assert [top_ho, ..] =
    cdragon.fuzzy_search_augments(catalog.augments, "healing")
  top_ho.tier |> should.equal(Gold)
}

pub fn cdragon_etag_cache_roundtrip_test() {
  let assert Ok(conn) = sqlight.open(":memory:")
  let assert Ok(Nil) = migrate.up(conn)
  let assert Ok(Nil) =
    cdragon.save_cached_catalog(
      conn,
      "en_us",
      Some("\"etag-v1\""),
      mini_json,
      1000,
    )

  let assert Ok(Some(#(Some(etag), payload))) =
    cdragon.load_cached_catalog(conn, "en_us")
  etag |> should.equal("\"etag-v1\"")
  let assert Ok(catalog) = cdragon.parse_catalog_json(payload)
  list.length(catalog.augments) |> should.equal(4)
}

pub fn normalize_icon_path_and_resolve_test() {
  cdragon.normalize_icon_path("") |> should.equal("")

  cdragon.normalize_icon_path(
    "ASSETS/Maps/TFT/Icons/Items/Hexcore/TFT_Item_SpearOfShojin.tex",
  )
  |> should.equal(
    "assets/maps/tft/icons/items/hexcore/tft_item_spearofshojin.png",
  )

  cdragon.normalize_icon_path("/ASSETS/UX/TraitIcons/Trait_Icon_Arcanist.DDS")
  |> should.equal("assets/ux/traiticons/trait_icon_arcanist.png")

  cdragon.resolve_icon_url("/cdragon/game", "ASSETS/Ahri.tex")
  |> should.equal("/cdragon/game/assets/ahri.png")
}

pub fn set19_unlockables_and_collab_test() {
  cdragon.is_dynamic_collab_trait("TFT19_Collab") |> should.be_true
  cdragon.is_dynamic_collab_trait("TFT19_KDA") |> should.be_false

  cdragon.set19_unlock_condition("TFT19_Sona")
  |> should.equal(Some(
    "Reach Level 10 and inspire Collab champions 20 times in player combat.",
  ))
  cdragon.set19_unlock_condition("TFT19_Smeech")
  |> should.equal(Some(
    "Reach Level 9 and activate 9 or more non-unique traits.",
  ))
  cdragon.set19_unlock_condition("TFT19_Nasus")
  |> should.equal(Some("Equip 2 items on a Classical champion."))
  cdragon.set19_unlock_condition("TFT19_Galio")
  |> should.equal(Some(
    "Reach Level 7 and have 2 Bodyguard, Juggernaut or Frontman traits active.",
  ))
  cdragon.set19_unlock_condition("TFT19_Ahri") |> should.equal(option.None)
}
