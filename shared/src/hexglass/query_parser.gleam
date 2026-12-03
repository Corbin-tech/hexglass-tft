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
  input
  |> parse_commands
  |> list.filter_map(fn(command) { command.1 })
}

pub fn parse_commands(
  input: String,
) -> List(#(String, Result(ExplorerFilter, Nil))) {
  let #(tokens, last, _) =
    string.to_graphemes(input)
    |> list.fold(#([], "", False), fn(state, char) {
      let #(tokens, token, quoted) = state
      case char, quoted, token {
        "\"", _, _ -> #(tokens, token <> char, !quoted)
        " ", False, "" | "\t", False, "" | "\n", False, "" | "\r", False, "" ->
          state
        " ", False, _ | "\t", False, _ | "\n", False, _ | "\r", False, _ -> #(
          [token, ..tokens],
          "",
          False,
        )
        _, _, _ -> #(tokens, token <> char, quoted)
      }
    })
  let parsed = case last {
    "" -> tokens
    _ -> [last, ..tokens]
  }
  parsed
  |> list.reverse
  |> list.map(fn(token) {
    let parts = string.split(token, "\"")
    let result = case int.is_even(list.length(parts)) {
      True -> Error(Nil)
      False -> parts |> string.join("") |> parse_single_token
    }
    #(token, result)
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
  case token {
    "!" <> rest -> parse_exclusion(rest)
    "+" <> rest -> parse_unit(rest)
    _ ->
      case string.lowercase(token) {
        "item:" <> _ -> parse_item(string.drop_start(token, 5))
        "trait:" <> _ -> parse_trait(string.drop_start(token, 6))
        "aug:" <> _ -> parse_augment(string.drop_start(token, 4))
        _ -> parse_unit(token)
      }
  }
}

fn parse_exclusion(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.lowercase(rest) {
    "item:" <> id if id != "" -> Ok(ExcludeItem(string.drop_start(rest, 5)))
    "trait:" <> id if id != "" -> Ok(ExcludeTrait(string.drop_start(rest, 6)))
    "aug:" <> id if id != "" -> Ok(ExcludeAugment(string.drop_start(rest, 4)))
    "item:" | "trait:" | "aug:" -> Error(Nil)
    id if id != "" -> Ok(ExcludeUnit(rest))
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
        Ok(tier) if tier >= 1 ->
          Ok(HasTrait(id, min_tier: tier, max_tier: None))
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
