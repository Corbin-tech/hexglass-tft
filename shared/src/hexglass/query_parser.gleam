import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import hexglass/domain.{
  type ExplorerFilter, type IntBounds, ExcludeAugment, ExcludeItem, ExcludeTrait,
  ExcludeUnit, HasAugment, HasItem, HasTrait, HasUnit, IntBounds, Stage21,
  Stage32, Stage42,
}
import hexglass/set19_catalog

/// Parses keyboard-first Explorer commands:
///   "+ahri"            -> HasUnit("ahri")
///   "+ahri:3"          -> HasUnit("ahri", stars == 3)
///   "+ahri:2+"         -> HasUnit("ahri", stars >= 2)
///   "+ahri:2+[ie,ie,-bt]#2-3" -> requires two IE, excludes BT, and counts 2–3 items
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
  |> parse_commands
  |> list.fold(#([], []), fn(acc, command) {
    let #(filters, invalid) = acc
    let #(token, parsed) = command
    case parsed {
      Ok(filter) -> #(list.append(filters, [filter]), invalid)
      Error(_) -> #(filters, list.append(invalid, [token]))
    }
  })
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
    HasUnit(id, stars, count, required, excluded) -> {
      let unit = case stars.min, stars.max {
        Some(lo), Some(hi) if lo == hi -> "+" <> id <> ":" <> int.to_string(lo)
        Some(lo), None -> "+" <> id <> ":" <> int.to_string(lo) <> "+"
        _, _ -> "+" <> id
      }
      let suffix = case count.min, count.max {
        Some(lo), Some(hi) if lo == hi -> "#" <> int.to_string(lo)
        Some(lo), Some(hi) ->
          "#" <> int.to_string(lo) <> "-" <> int.to_string(hi)
        _, _ -> ""
      }
      case required, excluded, suffix {
        [], [], "" -> unit
        _, _, _ -> {
          let items =
            list.append(required, list.map(excluded, fn(id) { "-" <> id }))
          unit <> "[" <> string.join(items, ",") <> "]" <> suffix
        }
      }
    }
    ExcludeUnit(id) -> "!" <> id
    HasTrait(id, tier, _) -> "trait:" <> id <> ":" <> int.to_string(tier)
    ExcludeTrait(id) -> "!trait:" <> id
    HasItem(id, Some(holder)) -> "item:" <> id <> "@" <> holder
    HasItem(id, None) -> "item:" <> id
    ExcludeItem(id) -> "!item:" <> id
    domain.ItemFamilyFilter(family, excluded) ->
      case excluded {
        True -> "!" <> set19_catalog.family_ref(family)
        False -> set19_catalog.family_ref(family)
      }
    domain.CleanSample(None) -> "clean:sample"
    domain.CleanSample(Some(holder)) -> "clean:sample@" <> holder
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
        "family:" <> key ->
          set19_catalog.parse_family(key)
          |> result.map(fn(family) { domain.ItemFamilyFilter(family, False) })
        "-" <> key ->
          set19_catalog.parse_family(key)
          |> result.map(fn(family) { domain.ItemFamilyFilter(family, True) })
        "clean:sample" -> Ok(domain.CleanSample(None))
        "clean:sample@" <> _ ->
          case string.split(string.drop_start(token, 13), "@") {
            [holder] if holder != "" -> Ok(domain.CleanSample(Some(holder)))
            _ -> Error(Nil)
          }
        "item:" <> _ -> parse_item(string.drop_start(token, 5))
        "trait:" <> _ -> parse_trait(string.drop_start(token, 6))
        "aug:" <> _ -> parse_augment(string.drop_start(token, 4))
        _ -> parse_unit(token)
      }
  }
}

fn parse_exclusion(rest: String) -> Result(ExplorerFilter, Nil) {
  case string.lowercase(rest) {
    "family:" <> key ->
      set19_catalog.parse_family(key)
      |> result.map(fn(family) { domain.ItemFamilyFilter(family, True) })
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
  case string.split_once(rest, "[") {
    Error(_) -> {
      use #(id, stars) <- result.try(parse_unit_stars(rest))
      Ok(HasUnit(id, stars, IntBounds(None, None), [], []))
    }
    Ok(#(unit, tail)) -> {
      use #(id, stars) <- result.try(parse_unit_stars(unit))
      use #(items, suffix) <- result.try(string.split_once(tail, "]"))
      use #(required, excluded) <- result.try(parse_unit_items(items))
      use count <- result.try(parse_item_count(suffix))
      Ok(HasUnit(id, stars, count, required, excluded))
    }
  }
}

fn parse_unit_stars(unit: String) -> Result(#(String, IntBounds), Nil) {
  case string.split(unit, ":") {
    [id] if id != "" ->
      case has_unit_delimiter(id) {
        True -> Error(Nil)
        False -> Ok(#(id, IntBounds(None, None)))
      }
    [id, spec] if id != "" -> {
      let minimum_only = string.ends_with(spec, "+")
      let number = case minimum_only {
        True -> string.drop_end(spec, 1)
        False -> spec
      }
      case has_unit_delimiter(id), int.parse(number) {
        False, Ok(star) if star >= 1 && star <= 4 -> {
          let max = case minimum_only {
            True -> None
            False -> Some(star)
          }
          Ok(#(id, IntBounds(Some(star), max)))
        }
        _, _ -> Error(Nil)
      }
    }
    _ -> Error(Nil)
  }
}

fn parse_unit_items(raw: String) -> Result(#(List(String), List(String)), Nil) {
  case raw {
    "" -> Ok(#([], []))
    _ ->
      string.split(raw, ",")
      |> list.try_fold(#([], []), fn(acc, token) {
        let #(required, excluded) = acc
        let item = string.trim(token)
        case item, has_unit_delimiter(item) {
          "", _ | "-", _ | _, True -> Error(Nil)
          "-" <> id, False -> {
            use id <- result.try(parse_unit_item(id, True))
            Ok(#(required, [id, ..excluded]))
          }
          _, False -> {
            use id <- result.try(parse_unit_item(item, False))
            Ok(#([id, ..required], excluded))
          }
        }
      })
      |> result.map(fn(items) {
        #(list.reverse(items.0), list.reverse(items.1))
      })
  }
}

fn parse_unit_item(id: String, excluded: Bool) -> Result(String, Nil) {
  case string.lowercase(id), excluded {
    "family:" <> key, _ ->
      set19_catalog.parse_family(key) |> result.map(set19_catalog.family_ref)
    key, True ->
      case set19_catalog.parse_family(key) {
        Ok(family) -> Ok(set19_catalog.family_ref(family))
        Error(_) -> Ok(id)
      }
    _, False -> Ok(id)
  }
}

fn has_unit_delimiter(value: String) -> Bool {
  string.contains(value, "[")
  || string.contains(value, "]")
  || string.contains(value, "#")
}

fn parse_item_count(suffix: String) -> Result(IntBounds, Nil) {
  case suffix {
    "" -> Ok(IntBounds(None, None))
    "#" <> counts ->
      case string.split(counts, "-") {
        [value] -> {
          use count <- result.try(parse_count_number(value))
          Ok(IntBounds(Some(count), Some(count)))
        }
        [low, high] -> {
          use low <- result.try(parse_count_number(low))
          use high <- result.try(parse_count_number(high))
          case low <= high {
            True -> Ok(IntBounds(Some(low), Some(high)))
            False -> Error(Nil)
          }
        }
        _ -> Error(Nil)
      }
    _ -> Error(Nil)
  }
}

fn parse_count_number(value: String) -> Result(Int, Nil) {
  case
    list.all(string.to_graphemes(value), fn(char) {
      string.contains("0123456789", char)
    })
  {
    True -> int.parse(value)
    False -> Error(Nil)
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
