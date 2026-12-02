import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import sqlight.{type Connection, type Error}

pub type AugmentTier {
  Silver
  Gold
  Prismatic
}

pub type UnitMeta {
  UnitMeta(
    api_name: String,
    name: String,
    cost: Int,
    icon: String,
    traits: List(String),
    unlock_condition: Option(String),
  )
}

pub type TraitMeta {
  TraitMeta(api_name: String, name: String, icon: String, is_dynamic: Bool)
}

pub type ItemMeta {
  ItemMeta(api_name: String, name: String, icon: String)
}

pub type AugmentMeta {
  AugmentMeta(api_name: String, name: String, tier: AugmentTier, icon: String)
}

pub type Catalog {
  Catalog(
    units: List(UnitMeta),
    traits: List(TraitMeta),
    items: List(ItemMeta),
    augments: List(AugmentMeta),
  )
}

pub fn parse_catalog_json(raw: String) -> Result(Catalog, json.DecodeError) {
  json.parse(raw, catalog_decoder())
}

/// Returns True for Set 19's per-game randomized Collab trait.
pub fn is_dynamic_collab_trait(api_name: String) -> Bool {
  string.contains(string.lowercase(api_name), "collab")
}

/// Canonical Set 19: Prismatic Tour unlock conditions for unlockable champions.
pub fn set19_unlock_condition(api_name: String) -> Option(String) {
  let lower = string.lowercase(api_name)
  case lower {
    "tft19_baronnashor" | "tft19_baron" ->
      Some(
        "Collect all 5 Mystical Instruments and deal 60,000 damage with Malzahar",
      )
    "tft19_rakan" ->
      Some("Win 4 combats in a row or lose 3 combats in a row at Level 8+")
    "tft19_smeech" -> Some("Level 9 and activate 9 or more non-unique traits")
    "tft19_sona" ->
      Some("Level 10 and inspire Collab champions 20 times in player combat")
    "tft19_akalitruedamage" ->
      Some("Earn 320 True Damage Bling without K/DA Akali unlocked")
    "tft19_akalikda" ->
      Some("Field 12 unique star levels of K/DA without True Damage Akali")
    "tft19_aphelios" -> Some("Field 2-star Alune or 2-star Yone")
    "tft19_gwen" -> Some("Have Ionic Spark fans cheer 250 times")
    "tft19_janna" -> Some("Earn 25 interest gold while fielding Xayah")
    "tft19_leesin" -> Some("Deal 40 player damage while fielding Xayah")
    "tft19_mordekaiser" -> Some("Field 9 unique star levels of Pentakill")
    "tft19_pyke" -> Some("Level 7 and end combat with 85 or more gold")
    "tft19_taliyah" ->
      Some("Start combat with a champion of each cost in a Beach Pop hex")
    "tft19_teemo" -> Some("Collect 900 Hyperpop Hype")
    "tft19_vladimir" -> Some("Level 8 with only 1 champion in the front 2 rows")
    "tft19_alistar" -> Some("Trigger Country Dreadsteed summon threshold")
    _ -> None
  }
}

/// Normalizes CommunityDragon `.tex`/`.dds` asset paths into lowercase `.png`
/// relative paths suitable for CDN or local proxy resolution.
pub fn normalize_icon_path(raw_icon: String) -> String {
  let trimmed = string.trim(raw_icon)
  case trimmed {
    "" -> ""
    _ -> {
      let lower = string.lowercase(trimmed)
      let stripped = case string.starts_with(lower, "/") {
        True -> string.drop_start(lower, 1)
        False -> lower
      }
      case string.ends_with(stripped, ".tex") {
        True -> string.drop_end(stripped, 4) <> ".png"
        False ->
          case string.ends_with(stripped, ".dds") {
            True -> string.drop_end(stripped, 4) <> ".png"
            False -> stripped
          }
      }
    }
  }
}

/// Resolves a raw CommunityDragon icon path against a base CDN or proxy prefix.
pub fn resolve_icon_url(base_url: String, raw_icon: String) -> String {
  let normalized = normalize_icon_path(raw_icon)
  case normalized {
    "" -> ""
    path ->
      case string.ends_with(base_url, "/") {
        True -> base_url <> path
        False -> base_url <> "/" <> path
      }
  }
}

pub fn catalog_decoder() -> decode.Decoder(Catalog) {
  let unit_dec = {
    use api_name <- decode.field("apiName", decode.string)
    use name <- decode.field("name", decode.string)
    use cost <- decode.field("cost", decode.int)
    use icon <- decode.field("icon", decode.string)
    use traits <- decode.optional_field(
      "traits",
      [],
      decode.list(decode.string),
    )
    use explicit_unlock <- decode.optional_field(
      "unlockCondition",
      None,
      decode.optional(decode.string),
    )
    let unlock_condition = case explicit_unlock {
      Some(_) as cond -> cond
      None -> set19_unlock_condition(api_name)
    }
    decode.success(UnitMeta(
      api_name:,
      name:,
      cost:,
      icon: normalize_icon_path(icon),
      traits:,
      unlock_condition:,
    ))
  }

  let trait_dec = {
    use api_name <- decode.field("apiName", decode.string)
    use name <- decode.field("name", decode.string)
    use icon <- decode.field("icon", decode.string)
    decode.success(TraitMeta(
      api_name:,
      name:,
      icon: normalize_icon_path(icon),
      is_dynamic: is_dynamic_collab_trait(api_name),
    ))
  }

  let raw_item_dec = {
    use api_name <- decode.field("apiName", decode.string)
    use name <- decode.field("name", decode.string)
    use icon <- decode.field("icon", decode.string)
    decode.success(#(api_name, name, normalize_icon_path(icon)))
  }

  use units <- decode.field("champions", decode.list(unit_dec))
  use traits <- decode.field("traits", decode.list(trait_dec))
  use raw_items <- decode.field("items", decode.list(raw_item_dec))

  let #(augments, items) =
    list.fold(raw_items, #([], []), fn(acc, entry) {
      let #(augs, its) = acc
      let #(api_name, name, icon) = entry
      case string.contains(string.lowercase(api_name), "augment") {
        True -> #(
          [
            AugmentMeta(
              api_name: string.lowercase(api_name),
              name:,
              tier: infer_augment_tier(api_name, name),
              icon:,
            ),
            ..augs
          ],
          its,
        )
        False -> #(augs, [ItemMeta(api_name:, name:, icon:), ..its])
      }
    })

  decode.success(Catalog(
    units:,
    traits:,
    items: list.reverse(items),
    augments: list.reverse(augments),
  ))
}

pub fn infer_augment_tier(api_name: String, name: String) -> AugmentTier {
  let lower_api = string.lowercase(api_name)
  let lower_name = string.lowercase(name)
  case
    string.ends_with(lower_name, " iii")
    || string.contains(lower_api, "prismatic")
    || string.contains(lower_api, "crown")
  {
    True -> Prismatic
    False ->
      case
        string.ends_with(lower_name, " ii")
        || string.contains(lower_api, "gold")
      {
        True -> Gold
        False -> Silver
      }
  }
}

/// Ranked fuzzy search for the 1.5s Alt+A Augment Logger ("pan" -> Pandora's Items).
pub fn fuzzy_search_augments(
  augments: List(AugmentMeta),
  query: String,
) -> List(AugmentMeta) {
  let needle = string.lowercase(string.trim(query))
  case needle {
    "" -> augments
    _ ->
      augments
      |> list.filter_map(fn(aug) {
        let lower_name = string.lowercase(aug.name)
        let lower_id = string.lowercase(aug.api_name)
        let score = score_match(needle, lower_name, lower_id)
        case score > 0 {
          True -> Ok(#(score, aug))
          False -> Error(Nil)
        }
      })
      |> list.sort(fn(a, b) {
        int.compare(b.0, a.0) |> order_tiebreak(a.1.name, b.1.name)
      })
      |> list.map(fn(pair) { pair.1 })
  }
}

fn order_tiebreak(ord: order.Order, a: String, b: String) -> order.Order {
  case ord {
    order.Eq -> string.compare(a, b)
    other -> other
  }
}

fn score_match(needle: String, name: String, id: String) -> Int {
  case string.starts_with(name, needle) {
    True -> 100
    False ->
      case string.contains(name, needle) {
        True -> 70
        False ->
          case acronym_matches(needle, name) {
            True -> 50
            False ->
              case string.contains(id, needle) {
                True -> 30
                False -> 0
              }
          }
      }
  }
}

fn acronym_matches(needle: String, name: String) -> Bool {
  let acronym =
    name
    |> string.split(" ")
    |> list.filter_map(fn(word) { string.first(word) })
    |> string.join("")
  string.starts_with(acronym, needle)
}

pub fn save_cached_catalog(
  conn: Connection,
  cache_key: String,
  etag: Option(String),
  payload: String,
  updated_at: Int,
) -> Result(Nil, Error) {
  let etag_val = case etag {
    Some(e) -> sqlight.text(e)
    None -> sqlight.null()
  }
  sqlight.query(
    "INSERT OR REPLACE INTO cdragon_meta (cache_key, etag, payload, updated_at) VALUES (?, ?, ?, ?)",
    on: conn,
    with: [
      sqlight.text(cache_key),
      etag_val,
      sqlight.text(payload),
      sqlight.int(updated_at),
    ],
    expecting: decode.dynamic,
  )
  |> result.replace(Nil)
}

pub fn load_cached_catalog(
  conn: Connection,
  cache_key: String,
) -> Result(Option(#(Option(String), String)), Error) {
  let row_dec = {
    use etag <- decode.field(0, decode.optional(decode.string))
    use payload <- decode.field(1, decode.string)
    decode.success(#(etag, payload))
  }
  use rows <- result.try(sqlight.query(
    "SELECT etag, payload FROM cdragon_meta WHERE cache_key = ? LIMIT 1",
    on: conn,
    with: [sqlight.text(cache_key)],
    expecting: row_dec,
  ))
  case rows {
    [first, ..] -> Ok(Some(first))
    [] -> Ok(None)
  }
}

pub fn encode_catalog(c: Catalog) -> json.Json {
  json.object([
    #(
      "units",
      json.array(c.units, fn(u) {
        json.object([
          #("api_name", json.string(u.api_name)),
          #("name", json.string(u.name)),
          #("cost", json.int(u.cost)),
          #("icon", json.string(u.icon)),
          #("traits", json.array(u.traits, json.string)),
          #("unlock_condition", json.nullable(u.unlock_condition, json.string)),
        ])
      }),
    ),
    #(
      "traits",
      json.array(c.traits, fn(t) {
        json.object([
          #("api_name", json.string(t.api_name)),
          #("name", json.string(t.name)),
          #("icon", json.string(t.icon)),
          #("is_dynamic", json.bool(t.is_dynamic)),
        ])
      }),
    ),
    #(
      "items",
      json.array(c.items, fn(i) {
        json.object([
          #("api_name", json.string(i.api_name)),
          #("name", json.string(i.name)),
          #("icon", json.string(i.icon)),
        ])
      }),
    ),
    #(
      "augments",
      json.array(c.augments, fn(a) {
        let tier_str = case a.tier {
          Silver -> "silver"
          Gold -> "gold"
          Prismatic -> "prismatic"
        }
        json.object([
          #("api_name", json.string(a.api_name)),
          #("name", json.string(a.name)),
          #("tier", json.string(tier_str)),
          #("icon", json.string(a.icon)),
        ])
      }),
    ),
  ])
}
