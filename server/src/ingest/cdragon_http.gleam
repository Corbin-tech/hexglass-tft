import gleam/bit_array
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/string
import ingest/cdragon
import ingest/riot_http
import sqlight.{type Connection}

pub const cdragon_tft_base =
  "https://raw.communitydragon.org/latest/cdragon/tft/"

pub type SyncOutcome {
  Synced(etag: Option(String), bytes: Int)
  NotModified(etag: Option(String))
  SyncFailed(reason: String)
}

pub fn catalog_url(locale: String) -> String {
  let clean = case string.trim(string.lowercase(locale)) {
    "" -> "en_us"
    loc -> loc
  }
  cdragon_tft_base <> clean <> ".json"
}

/// Performs an ETag-conditional pull of the live CommunityDragon TFT catalog
/// and caches it into SQLite `cdragon_meta`. Safe to call offline (returns
/// `SyncFailed` without clobbering existing cached metadata).
pub fn sync_live_catalog(
  conn: Connection,
  locale: String,
  now_unix: Int,
) -> SyncOutcome {
  let cached_etag = case cdragon.load_cached_catalog(conn, locale) {
    Ok(Some(#(etag, _))) -> etag
    _ -> None
  }
  let base_headers = [
    #("Accept", "application/json"),
    #("User-Agent", "Hexglass/0.2"),
  ]
  let headers = case cached_etag {
    Some(etag) -> [#("If-None-Match", etag), ..base_headers]
    None -> base_headers
  }

  case riot_http.raw_http_get(catalog_url(locale), headers, 15_000) {
    Error(reason) -> SyncFailed("Network error: " <> reason)
    Ok(#(304, _resp_headers, _body)) -> NotModified(cached_etag)
    Ok(#(status, resp_headers, body)) if status >= 200 && status < 300 -> {
      let next_etag = riot_http.find_header(resp_headers, "etag")
      case
        cdragon.save_cached_catalog(conn, locale, next_etag, body, now_unix)
      {
        Ok(Nil) ->
          Synced(
            etag: next_etag,
            bytes: bit_array.byte_size(bit_array.from_string(body)),
          )
        Error(_) -> SyncFailed("Failed to persist catalog into SQLite")
      }
    }
    Ok(#(status, _, _)) ->
      SyncFailed("CommunityDragon returned HTTP " <> int.to_string(status))
  }
}
