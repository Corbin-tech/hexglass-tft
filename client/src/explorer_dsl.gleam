import api/client.{type CatalogMetadata}
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type ExplorerFilter, ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit,
  HasAugment, HasItem, HasTrait, HasUnit,
}
import hexglass/query_parser
import hexglass/set19_catalog

type IdKind {
  UnitId
  ItemId
  TraitId
  AugmentId
}

pub fn resolve(
  input: String,
  catalog: CatalogMetadata,
) -> #(List(ExplorerFilter), List(String)) {
  let units = list.map(catalog.units, fn(u) { #(u.api_name, u.name) })
  let items = list.map(catalog.items, fn(i) { #(i.api_name, i.name) })
  let traits = list.map(catalog.traits, fn(t) { #(t.api_name, t.name) })
  let augments = list.map(catalog.augments, fn(a) { #(a.api_name, a.name) })

  query_parser.parse_commands(input)
  |> list.fold(#([], []), fn(acc, command) {
    let #(filters, unresolved) = acc
    let #(token, parsed) = command
    let resolved = {
      use filter <- result.try(parsed)
      case filter {
        HasUnit(id, stars, count, required, excluded) -> {
          let resolve_item = fn(id) {
            case set19_catalog.parse_family_ref(id) {
              Ok(family) -> Ok(set19_catalog.family_ref(family))
              Error(_) -> resolve_id(id, items, ItemId)
            }
          }
          use id <- result.try(resolve_id(id, units, UnitId))
          use required <- result.try(list.try_map(required, resolve_item))
          use excluded <- result.try(list.try_map(excluded, resolve_item))
          Ok(HasUnit(id, stars, count, required, excluded))
        }
        ExcludeUnit(id) ->
          resolve_id(id, units, UnitId) |> result.map(ExcludeUnit)
        HasItem(id, None) ->
          resolve_id(id, items, ItemId)
          |> result.map(fn(id) { HasItem(id, None) })
        HasItem(id, Some(holder)) -> {
          use id <- result.try(resolve_id(id, items, ItemId))
          use holder <- result.try(resolve_id(holder, units, UnitId))
          Ok(HasItem(id, Some(holder)))
        }
        ExcludeItem(id) ->
          resolve_id(id, items, ItemId) |> result.map(ExcludeItem)
        domain.ItemFamilyFilter(..) | domain.CleanSample(None) -> Ok(filter)
        domain.CleanSample(Some(holder)) ->
          resolve_id(holder, units, UnitId)
          |> result.map(fn(id) { domain.CleanSample(Some(id)) })
        HasTrait(id, ..) ->
          resolve_id(id, traits, TraitId)
          |> result.map(fn(id) { HasTrait(..filter, trait_id: id) })
        ExcludeTrait(id) ->
          resolve_id(id, traits, TraitId) |> result.map(ExcludeTrait)
        HasAugment(id, ..) ->
          resolve_id(id, augments, AugmentId)
          |> result.map(fn(id) { HasAugment(..filter, augment_id: id) })
        ExcludeAugment(id) ->
          resolve_id(id, augments, AugmentId) |> result.map(ExcludeAugment)
      }
    }
    case resolved {
      Ok(filter) -> #([filter, ..filters], unresolved)
      Error(_) -> #(filters, [token, ..unresolved])
    }
  })
  |> fn(acc) { #(list.reverse(acc.0), list.reverse(acc.1)) }
}

fn resolve_id(
  input: String,
  options: List(#(String, String)),
  kind: IdKind,
) -> Result(String, Nil) {
  let key = string.lowercase(input)
  case list.find(options, fn(option) { string.lowercase(option.0) == key }) {
    Ok(option) -> Ok(option.0)
    Error(_) ->
      case matching_ids(options, fn(_, name) { name == key }) {
        [id] -> Ok(id)
        [] ->
          case
            matching_ids(options, fn(id, name) {
              string.starts_with(id, key)
              || string.starts_with(name, key)
              || list.any(string.split(name, " "), fn(word) {
                string.starts_with(word, key)
              })
            })
          {
            [id] -> Ok(id)
            [] ->
              case is_canonical_id(key, kind) {
                True -> Ok(input)
                False -> Error(Nil)
              }
            candidates if kind == ItemId ->
              case
                list.filter(candidates, fn(id) {
                  list.any(set19_catalog.regular_items(), fn(item) {
                    string.lowercase(item.api_name) == string.lowercase(id)
                  })
                })
              {
                [id] -> Ok(id)
                _ -> Error(Nil)
              }
            _ -> Error(Nil)
          }
        _ -> Error(Nil)
      }
  }
}

fn is_canonical_id(id: String, kind: IdKind) -> Bool {
  case id {
    "tft_item_" <> suffix -> kind == ItemId && is_id_suffix(suffix)
    "tft" <> rest ->
      case string.split_once(rest, "_") {
        Ok(#(set, suffix)) ->
          set != ""
          && list.all(string.to_graphemes(set), fn(char) {
            string.contains("0123456789", char)
          })
          && case suffix {
            "item_" <> name -> kind == ItemId && is_id_suffix(name)
            "augment_" <> name -> kind == AugmentId && is_id_suffix(name)
            _ -> { kind == UnitId || kind == TraitId } && is_id_suffix(suffix)
          }
        Error(_) -> False
      }
    _ -> False
  }
}

fn is_id_suffix(suffix: String) -> Bool {
  suffix != ""
  && list.all(string.to_graphemes(suffix), fn(char) {
    string.contains("abcdefghijklmnopqrstuvwxyz0123456789_", char)
  })
}

fn matching_ids(
  options: List(#(String, String)),
  matches: fn(String, String) -> Bool,
) -> List(String) {
  options
  |> list.filter_map(fn(option) {
    case matches(string.lowercase(option.0), string.lowercase(option.1)) {
      True -> Ok(option.0)
      False -> Error(Nil)
    }
  })
  |> list.unique
}
