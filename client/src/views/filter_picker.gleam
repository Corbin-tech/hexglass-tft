import api/client.{
  type AugmentOption, type CatalogMetadata, type ItemOption, type TraitOption,
  type UnitOption, CatalogMetadata, ItemOption, TraitOption, UnitOption,
}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import hexglass/collab_solver
import hexglass/domain.{
  type ExplorerFilter, ExcludeAugment, ExcludeItem, ExcludeTrait, ExcludeUnit,
  HasAugment, HasItem, HasTrait, HasUnit, IntBounds, Stage21,
}
import hexglass/set19_catalog
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg
import lustre/event
import ui/icons.{GoldBadge, PrismaticBadge, SilverBadge}
import views/augment_logger

pub type FilterCategory {
  CatUnits
  CatItems
  CatTraits
  CatAugments
}

pub type PickerConfig(msg) {
  PickerConfig(
    category: FilterCategory,
    query: String,
    catalog: CatalogMetadata,
    on_select_category: fn(FilterCategory) -> msg,
    on_query_input: fn(String) -> msg,
    on_add_filter: fn(ExplorerFilter) -> msg,
    on_add_holder_family: fn(domain.ItemFamily, Bool) -> msg,
    holder: Option(String),
    on_close: msg,
  )
}

pub fn fallback_catalog() -> CatalogMetadata {
  let seven_costs = [
    UnitOption(
      "TFT19_Sona",
      "Sona",
      7,
      "",
      ["Producer", "Collab"],
      Some("Level 10 and inspire Collab champions 20 times in player combat"),
    ),
    UnitOption(
      "TFT19_Smeech",
      "Smeech",
      7,
      "",
      ["Jazz", "Slayer"],
      Some("Level 9 and activate 9 or more non-unique traits"),
    ),
    UnitOption(
      "TFT19_BaronNashor",
      "Baron Nashor",
      7,
      "",
      ["One Monster Band"],
      Some(
        "Collect all 5 Mystical Instruments and deal 60,000 damage with Malzahar",
      ),
    ),
    UnitOption(
      "TFT19_Rakan",
      "Rakan",
      7,
      "",
      ["Boy Band"],
      Some("Win 4 combats in a row or lose 3 combats in a row at Level 8+"),
    ),
  ]
  let pool_units =
    list.map(collab_solver.set19_collab_pool(), fn(u) {
      UnitOption(
        u.unit_id,
        u.name,
        u.cost,
        "",
        u.traits,
        set19_catalog.lookup_unlock_condition(u.unit_id),
      )
    })
  let all_traits =
    list.map(set19_catalog.all_set19_trait_names(), fn(t) {
      let api_id =
        "TFT19_"
        <> {
          t
          |> string.replace(" ", "")
          |> string.replace("/", "")
          |> string.replace("&", "")
        }
      TraitOption(api_id, t, "", t == "Collab")
    })
  let all_items =
    list.map(set19_catalog.all_set19_items(), fn(it) {
      ItemOption(it.api_name, it.name, "")
    })
  CatalogMetadata(
    units: list.append(seven_costs, pool_units),
    traits: all_traits,
    items: all_items,
    augments: augment_logger.fallback_augments(),
  )
}

pub fn view(cfg: PickerConfig(msg)) -> Element(msg) {
  html.div(
    [
      attribute.class("hg-picker-panel"),
      attribute.attribute("data-test-id", "guided-filter-picker"),
    ],
    [
      html.div([attribute.class("hg-picker-header")], [
        html.div([attribute.class("hg-picker-tabs")], [
          cat_tab("UNITS", CatUnits, cfg.category, "picker-cat-units", cfg),
          cat_tab("ITEMS", CatItems, cfg.category, "picker-cat-items", cfg),
          cat_tab("TRAITS", CatTraits, cfg.category, "picker-cat-traits", cfg),
          cat_tab(
            "AUGMENTS",
            CatAugments,
            cfg.category,
            "picker-cat-augments",
            cfg,
          ),
        ]),
        html.button(
          [
            attribute.type_("button"),
            attribute.class("hg-tab"),
            attribute.attribute("data-test-id", "picker-close-btn"),
            event.on_click(cfg.on_close),
          ],
          [html.text("CLOSE")],
        ),
      ]),
      html.input([
        attribute.class("hg-cmd-input hg-bookmark-input"),
        attribute.attribute("data-test-id", "picker-search-input"),
        attribute.attribute(
          "aria-label",
          "Search units, items, traits, or augments",
        ),
        attribute.placeholder("Search units, items, traits, or augments..."),
        attribute.value(cfg.query),
        event.on_input(cfg.on_query_input),
      ]),
      view_picker_results(cfg),
    ],
  )
}

fn view_picker_results(cfg: PickerConfig(msg)) -> Element(msg) {
  let #(total, rows) = case cfg.category {
    CatUnits -> {
      let matched = filter_units(cfg.catalog.units, cfg.query)
      #(
        list.length(matched),
        matched
          |> list.take(8)
          |> list.map(fn(u) { view_unit_row(u, cfg.on_add_filter) }),
      )
    }
    CatItems -> {
      let matched = filter_items(cfg.catalog.items, cfg.query)
      let key = string.lowercase(string.trim(cfg.query))
      let families =
        list.filter(set19_catalog.filter_families(), fn(family) {
          string.contains(family_label(family) |> string.lowercase, key)
        })
      #(
        list.length(families) + list.length(matched),
        list.append(
          list.map(families, fn(family) { view_family_row(family, cfg) }),
          matched
            |> list.take(8 - list.length(families))
            |> list.map(fn(i) { view_item_row(i, cfg.on_add_filter) }),
        ),
      )
    }
    CatTraits -> {
      let matched = filter_traits(cfg.catalog.traits, cfg.query)
      #(
        list.length(matched),
        matched
          |> list.take(8)
          |> list.map(fn(t) { view_trait_row(t, cfg.on_add_filter) }),
      )
    }
    CatAugments -> {
      let matched = filter_augments(cfg.catalog.augments, cfg.query)
      #(
        list.length(matched),
        matched
          |> list.take(8)
          |> list.map(fn(a) { view_augment_row(a, cfg.on_add_filter) }),
      )
    }
  }
  let shown = list.length(rows)
  case rows {
    [] ->
      html.div(
        [
          attribute.class("hg-picker-list"),
          attribute.attribute("data-test-id", "picker-empty"),
        ],
        [
          html.span([attribute.class("num hg-muted")], [
            html.text("NO MATCHING FILTERS FOR \"" <> cfg.query <> "\""),
          ]),
        ],
      )
    _ ->
      html.div(
        [attribute.class("hg-picker-list")],
        list.append(rows, case total > shown {
          True -> [
            html.span(
              [
                attribute.class("num hg-muted"),
                attribute.attribute("data-test-id", "picker-cap-note"),
              ],
              [
                html.text(
                  "Showing "
                  <> int.to_string(shown)
                  <> " of "
                  <> int.to_string(total)
                  <> " — refine search to narrow",
                ),
              ],
            ),
          ]
          False -> []
        }),
      )
  }
}

fn cat_tab(
  label: String,
  cat: FilterCategory,
  active: FilterCategory,
  test_id: String,
  cfg: PickerConfig(msg),
) -> Element(msg) {
  let cls = case cat == active {
    True -> "hg-tab hg-tab--active"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class(cls),
      attribute.attribute("aria-pressed", case cat == active {
        True -> "true"
        False -> "false"
      }),
      attribute.attribute("data-test-id", test_id),
      event.on_click(cfg.on_select_category(cat)),
    ],
    [html.text(label)],
  )
}

fn matches_query(query: String, name: String, api_name: String) -> Bool {
  let needle = string.lowercase(string.trim(query))
  case needle {
    "" -> True
    _ ->
      string.contains(string.lowercase(name), needle)
      || string.contains(string.lowercase(api_name), needle)
  }
}

pub fn filter_units(units: List(UnitOption), q: String) -> List(UnitOption) {
  list.filter(units, fn(u) { matches_query(q, u.name, u.api_name) })
}

fn filter_items(items: List(ItemOption), q: String) -> List(ItemOption) {
  list.filter(items, fn(i) { matches_query(q, i.name, i.api_name) })
}

fn filter_traits(traits: List(TraitOption), q: String) -> List(TraitOption) {
  list.filter(traits, fn(t) { matches_query(q, t.name, t.api_name) })
}

fn filter_augments(
  augs: List(AugmentOption),
  q: String,
) -> List(AugmentOption) {
  list.filter(augs, fn(a) { matches_query(q, a.name, a.api_name) })
}

fn view_unit_row(
  u: UnitOption,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  html.div([attribute.class("hg-picker-row")], [
    html.div([attribute.class("hg-picker-entity")], [
      // Decorative beside the adjacent name text: hide the portrait's
      // duplicated alt from the accessibility tree (audit R4-6).
      html.span([attribute.attribute("aria-hidden", "true")], [
        icons.unit_portrait(u.name, u.icon, u.cost, 1),
      ]),
      html.span([], [html.text(u.name)]),
      case u.unlock_condition {
        Some(cond) -> icons.unlock_tag(cond)
        None -> element.none()
      },
    ]),
    html.div([attribute.class("hg-picker-actions")], [
      action_btn(
        "+ ANY",
        "picker-unit-any-" <> u.api_name,
        False,
        on_add(
          HasUnit(
            u.api_name,
            IntBounds(None, None),
            IntBounds(None, None),
            [],
            [],
          ),
        ),
      ),
      action_btn(
        "+ 2*+",
        "picker-unit-2star-" <> u.api_name,
        False,
        on_add(
          HasUnit(
            u.api_name,
            IntBounds(Some(2), None),
            IntBounds(None, None),
            [],
            [],
          ),
        ),
      ),
      action_btn(
        "+ 3*",
        "picker-unit-3star-" <> u.api_name,
        False,
        on_add(
          HasUnit(
            u.api_name,
            IntBounds(Some(3), Some(3)),
            IntBounds(None, None),
            [],
            [],
          ),
        ),
      ),
      action_btn(
        "! EXCL",
        "picker-unit-excl-" <> u.api_name,
        True,
        on_add(ExcludeUnit(u.api_name)),
      ),
    ]),
  ])
}

fn family_label(family: domain.ItemFamily) -> String {
  case family {
    domain.Artifact -> "Artifacts / Ornn"
    domain.Radiant -> "Radiants"
    domain.Emblem -> "Emblems"
    domain.Support -> "Support"
  }
}

fn view_family_row(
  family: domain.ItemFamily,
  cfg: PickerConfig(msg),
) -> Element(msg) {
  let key = set19_catalog.family_key(family)
  html.div([attribute.class("hg-picker-row")], [
    html.span([attribute.class("hg-picker-entity")], [
      html.text(family_label(family)),
    ]),
    html.div([attribute.class("hg-picker-actions")], [
      action_btn(
        "+ BOARD",
        "picker-family-inc-" <> key,
        False,
        cfg.on_add_filter(domain.ItemFamilyFilter(family, False)),
      ),
      action_btn(
        "! BOARD",
        "picker-family-excl-" <> key,
        True,
        cfg.on_add_filter(domain.ItemFamilyFilter(family, True)),
      ),
      case cfg.holder {
        None -> element.none()
        Some(_) ->
          action_btn(
            "+ HOLDER",
            "picker-family-holder-inc-" <> key,
            False,
            cfg.on_add_holder_family(family, False),
          )
      },
      case cfg.holder {
        None -> element.none()
        Some(_) ->
          action_btn(
            "! HOLDER",
            "picker-family-holder-excl-" <> key,
            True,
            cfg.on_add_holder_family(family, True),
          )
      },
    ]),
  ])
}

fn view_item_row(
  i: ItemOption,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  html.div([attribute.class("hg-picker-row")], [
    html.div([attribute.class("hg-picker-entity")], [
      icons.item_icon(i.name, i.icon),
      html.span([], [html.text(i.name)]),
    ]),
    html.div([attribute.class("hg-picker-actions")], [
      action_btn(
        "+ INCLUDE",
        "picker-item-inc-" <> i.api_name,
        False,
        on_add(HasItem(i.api_name, None)),
      ),
      action_btn(
        "! EXCL",
        "picker-item-excl-" <> i.api_name,
        True,
        on_add(ExcludeItem(i.api_name)),
      ),
    ]),
  ])
}

/// Trait badge for picker rows. Unlike `icons.trait_badge` it renders no tier
/// number: the picker offers several thresholds per trait (+2+, +4+) and none
/// is selected, so a hardcoded level would fabricate a "2" beside every row
/// (audit R4-4). Mirrors the badge chrome so rows stay visually consistent.
fn picker_trait_badge(name: String, icon_url: String) -> Element(msg) {
  let trimmed = string.trim(icon_url)
  let icon = case string.starts_with(trimmed, "https://") {
    True ->
      html.img([
        attribute.class("hg-trait-img"),
        attribute.src(trimmed),
        // The badge's own name text is adjacent: the image is decorative.
        attribute.alt(""),
        attribute.attribute("loading", "lazy"),
      ])
    False ->
      svg.svg(
        [
          attribute.class("hg-trait-pip"),
          attribute.attribute("viewBox", "0 0 12 12"),
          attribute.attribute("aria-hidden", "true"),
        ],
        [
          svg.polygon([
            attribute.attribute("points", "6,1 11,3.5 11,8.5 6,11 1,8.5 1,3.5"),
          ]),
        ],
      )
  }
  html.span(
    [attribute.class("hg-trait-badge"), attribute.attribute("title", name)],
    [icon, html.span([], [html.text(name)])],
  )
}

fn view_trait_row(
  t: TraitOption,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  html.div([attribute.class("hg-picker-row")], [
    html.div([attribute.class("hg-picker-entity")], [
      picker_trait_badge(t.name, t.icon),
      case t.is_dynamic {
        True -> icons.dynamic_trait_tag()
        False -> element.none()
      },
    ]),
    html.div([attribute.class("hg-picker-actions")], [
      action_btn(
        "+ 2+",
        "picker-trait-2-" <> t.api_name,
        False,
        on_add(HasTrait(t.api_name, 2, None)),
      ),
      action_btn(
        "+ 4+",
        "picker-trait-4-" <> t.api_name,
        False,
        on_add(HasTrait(t.api_name, 4, None)),
      ),
      action_btn(
        "! EXCL",
        "picker-trait-excl-" <> t.api_name,
        True,
        on_add(ExcludeTrait(t.api_name)),
      ),
    ]),
  ])
}

fn view_augment_row(
  a: AugmentOption,
  on_add: fn(ExplorerFilter) -> msg,
) -> Element(msg) {
  let badge_tier = case a.tier {
    "prismatic" -> PrismaticBadge
    "gold" -> GoldBadge
    _ -> SilverBadge
  }
  html.div([attribute.class("hg-picker-row")], [
    html.div([attribute.class("hg-picker-entity")], [
      icons.augment_badge(a.name, "", badge_tier),
    ]),
    html.div([attribute.class("hg-picker-actions")], [
      action_btn(
        "+ ANY",
        "picker-aug-any-" <> a.api_name,
        False,
        on_add(HasAugment(a.api_name, None)),
      ),
      action_btn(
        "+ 2-1",
        "picker-aug-21-" <> a.api_name,
        False,
        on_add(HasAugment(a.api_name, Some(Stage21))),
      ),
      action_btn(
        "! EXCL",
        "picker-aug-excl-" <> a.api_name,
        True,
        on_add(ExcludeAugment(a.api_name)),
      ),
    ]),
  ])
}

fn action_btn(
  label: String,
  test_id: String,
  is_exclude: Bool,
  msg: msg,
) -> Element(msg) {
  let cls = case is_exclude {
    True -> "hg-tab hg-tab--danger"
    False -> "hg-tab"
  }
  html.button(
    [
      attribute.type_("button"),
      attribute.class(cls),
      attribute.attribute("data-test-id", test_id),
      event.on_click(msg),
    ],
    [html.text(label)],
  )
}
