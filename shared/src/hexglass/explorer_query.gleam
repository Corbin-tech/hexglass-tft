import gleam/list
import gleam/option.{type Option, None, Some}
import hexglass/domain.{type ExplorerFilter, HasUnit}

pub fn single_unit_filter_id(filters: List(ExplorerFilter)) -> Option(String) {
  let units =
    list.filter_map(filters, fn(filter) {
      case filter {
        HasUnit(id, ..) -> Ok(id)
        _ -> Error(Nil)
      }
    })
  case units {
    [id] -> Some(id)
    _ -> None
  }
}
