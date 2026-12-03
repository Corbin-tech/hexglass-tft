// T-103: the page origin decides the API base (see api/client.gleam).
export function current_origin() {
  return typeof window !== "undefined" && window.location
    ? window.location.origin || ""
    : "";
}
