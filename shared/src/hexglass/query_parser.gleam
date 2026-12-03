import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import hexglass/domain.{
  type ExplorerFilter, ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit,
  HasAugment, HasItem, HasTrait, HasUnit, IntBounds, Stage21, Stage32, Stage42,
}

/// Parses keyboard-first Explorer commands:
///   "+ahri"            -> HasUnit("ahri")
///   "+ahri:3"          -> HasUnit("ahri", stars == 3)
///   "+ahri:2+"         -> HasUnit("ahri", stars >= 2)
///   "!ahri"            -> ExcludeUnit("ahri")
///   "item:shojin"      -> HasItem("shojin", None)
///   "item:shojin@ahri" -> HasItem("shojin", Some("ahri"))
///   "!item:bt"         -> ExcludeItem("bt")
///   "trait:arcanist:4" -> HasTrait("arcanist", min_tier: 4)
///   "!trait:arcanist"  -> ExcludeTrait("arcanist")
///   "aug:2-1:pandoras" -> HasAugment("pandoras", Some(Stage21))
///   "!aug:pandoras"    -> ExcludeAugment("pandoras")
pub fn parse_tokens(input: String) -> List(ExplorerFilter) {
  let #(filters, _) = parse_tokens_strict(input)
  filters
}

/// Parses DSL tokens while also returning any invalid/unrecognized tokens
/// so the UI can surface inline feedback instead of silently dropping them.
pub fn parse_tokens_strict(
  input: String,
) -> #(List(ExplorerFilter), List(String)) {
  input
  |> string.trim
  |> string.split(" ")
  |> list.filter(fn(t) { t != "" })
  |> list.fold(#([], []), fn(acc, tok) {
    let #(ok_list, bad_list) = acc
    case parse_single_token(tok) {
      Ok(f) -> #(list.append(ok_list, [f]), bad_list)
      Error(_) -> #(ok_list, list.append(bad_list, [tok]))
    }
  })
}

/// Canonical string form for filter pills and URL/bookmark serialization.
pub fn format_filter(filter: ExplorerFilter) -> String {
  case filter {
    HasUnit(id, stars, _items, _req, _exc) ->
      case stars.min, stars.max {
        Some(lo), Some(hi) if lo == hi -> "+" <> id <> ":" <> int.to_string(lo)
        Some(lo), None -> "+" <> id <> ":" <> int.to_string(lo) <> "+"
        _, _ -> "+" <> id
      }
    ExcludeUnit(id) -> "!" <> id
    HasTrait(id, tier, _) -> "trait:" <> id <> ":" <> int.to_string(tier)
    ExcludeTrait(id) -> "!trait:" <> id
    HasItem(id, Some(holder)) -> "item:" <> id <> "@" <> holder
    HasItem(id, None) -> "item:" <> id
    ExcludeItem(id) -> "!item:" <> id
    HasAugment(id, Some(stage)) ->
      "aug:" <> domain.stage_to_string(stage) <> ":" <> id
    HasAugment(id, None) -> "aug:" <> id
    ExcludeAugment(id) -> "!aug:" <> id
  }
}

fn parse_single_token(token: String) -> Result(ExplorerFilter, Nil) {
  let lowered = string.lowercase(token)
  case lowered {
    "!" <> rest -> parse_exclusion(rest)
    "+" <> rest -> parse_unit(rest)
    "item:" <> rest -> parse_item(rest)
    "trait:" <> rest -> parse_trait(rest)
    "aug:" <> rest -> parse_augment(rest)
    _ -> parse_unit(lowered)
  }
}

fn parse_exclusion(rest: String) -> Result(ExplorerFilter, Nil) {
  case rest {
    "item:" <> id if id != "" -> Ok(ExcludeItem(id))
    "trait:" <> id if id != "" -> Ok(ExcludeTrait(id))
    "aug:" <> id if id != "" -> Ok(ExcludeAugment(id))
    id if id != "" -> Ok(ExcludeUnit(id))
    _ -> Error(Nil)
  }
}

fn parse_item(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.split(rest, "@") {
    [item_id] if item_id != "" -> Ok(HasItem(item_id, None))
    [item_id, holder] if item_id != "" && holder != "" ->
      Ok(HasItem(item_id, Some(holder)))
    _ -> Error(Nil)
  }
}

fn parse_unit(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.split(rest, ":") {
    [id] if id != "" ->
      Ok(HasUnit(id, IntBounds(None, None), IntBounds(None, None), [], []))
    [id, star_spec] if id != "" ->
      case string.ends_with(star_spec, "+") {
        True -> {
          let trimmed = string.drop_end(star_spec, 1)
          case int.parse(trimmed) {
            Ok(star) if star >= 1 && star <= 4 ->
              Ok(
                HasUnit(
                  id,
                  IntBounds(Some(star), None),
                  IntBounds(None, None),
                  [],
                  [],
                ),
              )
            _ -> Error(Nil)
          }
        }
        False ->
          case int.parse(star_spec) {
            Ok(star) if star >= 1 && star <= 4 ->
              Ok(
                HasUnit(
                  id,
                  IntBounds(Some(star), Some(star)),
                  IntBounds(None, None),
                  [],
                  [],
                ),
              )
            _ -> Error(Nil)
          }
      }
    _ -> Error(Nil)
  }
}

fn parse_trait(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.split(rest, ":") {
    [id, tier_str] if id != "" ->
      case int.parse(tier_str) {
        Ok(tier) if tier >= 1 -> Ok(HasTrait(id, min_tier: tier, max_tier: None))
        _ -> Error(Nil)
      }
    [id] if id != "" -> Ok(HasTrait(id, min_tier: 1, max_tier: None))
    _ -> Error(Nil)
  }
}

fn parse_augment(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.split(rest, ":") {
    ["2-1", id] if id != "" -> Ok(HasAugment(id, Some(Stage21)))
    ["3-2", id] if id != "" -> Ok(HasAugment(id, Some(Stage32)))
    ["4-2", id] if id != "" -> Ok(HasAugment(id, Some(Stage42)))
    [id] if id != "" -> Ok(HasAugment(id, None))
    _ -> Error(Nil)
  }
}
