import gleam/list
import gleam/option.{type Option, None, Some}
import hexglass/domain.{type ExplorerFilter, CleanSample, HasItem, HasUnit}

pub fn single_unit_filter_id(filters: List(ExplorerFilter)) -> Option(String) {
  case unit_filter_ids(filters) {
    [id] -> Some(id)
    _ -> None
  }
}

fn unit_filter_ids(filters: List(ExplorerFilter)) -> List(String) {
  list.filter_map(filters, fn(filter) {
    case filter {
      HasUnit(id, ..) -> Ok(id)
      _ -> Error(Nil)
    }
  })
}

pub fn single_board_item_filter_id(
  filters: List(ExplorerFilter),
) -> Option(String) {
  let ids =
    list.filter_map(filters, fn(filter) {
      case filter {
        HasItem(id, None) -> Ok(id)
        _ -> Error(Nil)
      }
    })
  case ids {
    [id] -> Some(id)
    _ -> None
  }
}

pub fn clean_sample_filter(
  filters: List(ExplorerFilter),
) -> Result(ExplorerFilter, Nil) {
  case unit_filter_ids(filters) {
    [] -> Ok(CleanSample(None))
    [id] -> Ok(CleanSample(Some(id)))
    _ -> Error(Nil)
  }
}

pub fn is_clean_sample(filter: ExplorerFilter) -> Bool {
  case filter {
    CleanSample(_) -> True
    _ -> False
  }
}
