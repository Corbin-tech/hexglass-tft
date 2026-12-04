import gleam/bit_array
import gleam/string

@external(erlang, "hexglass_crypto_ffi", "hmac_sha256_hex")
fn ffi_hmac_sha256_hex(secret: BitArray, payload: BitArray) -> BitArray

@external(erlang, "hexglass_crypto_ffi", "constant_time_eq")
fn ffi_constant_time_eq(a: BitArray, b: BitArray) -> Bool

@external(erlang, "hexglass_crypto_ffi", "hkdf_sha256_32")
fn ffi_hkdf_sha256_32(ikm: BitArray, salt: BitArray, info: BitArray) -> BitArray

@external(erlang, "hexglass_crypto_ffi", "sha256_hex")
fn ffi_sha256_hex(data: BitArray) -> String

/// T-133: a member's id inside one group:
/// `HMAC-SHA256(HKDF(group_secret, salt = "hexglass-member-id",
/// info = group_id), puuid)`, 128 bits as hex. Keyed and per group, so the
/// same player is unlinkable across groups, and irreversible.
pub fn member_id(
  group_secret: String,
  group_id: String,
  puuid: String,
) -> String {
  let key =
    ffi_hkdf_sha256_32(
      bit_array.from_string(group_secret),
      bit_array.from_string("hexglass-member-id"),
      bit_array.from_string(group_id),
    )
  let mac = ffi_hmac_sha256_hex(key, bit_array.from_string(puuid))
  case bit_array.to_string(mac) {
    Ok(hex) -> "m_" <> string.slice(hex, 0, 32)
    Error(_) -> ""
  }
}

/// SHA-256 of a bundle's signed text (the chain link).
pub fn bundle_hash(ndjson_payload: String) -> String {
  ffi_sha256_hex(bit_array.from_string(ndjson_payload))
}

pub type SignedEnvelope {
  SignedEnvelope(
    group_id: String,
    algorithm: String,
    signature_hex: String,
    ndjson_payload: String,
  )
}

/// Signs an opt-in group NDJSON export payload with HMAC-SHA256.
pub fn sign_ndjson(
  group_id: String,
  secret: String,
  ndjson_payload: String,
) -> SignedEnvelope {
  let sig = compute_mac_hex(secret, group_id <> "\n" <> ndjson_payload)
  SignedEnvelope(
    group_id:,
    algorithm: "HMAC-SHA256",
    signature_hex: sig,
    ndjson_payload:,
  )
}

/// Verifies a signed NDJSON envelope using constant-time MAC comparison.
/// Rejects empty secrets, mismatched algorithms, or tampered payloads.
pub fn verify_envelope(secret: String, env: SignedEnvelope) -> Bool {
  case string.trim(secret), env.algorithm {
    "", _ -> False
    _, "HMAC-SHA256" -> {
      let expected =
        compute_mac_hex(secret, env.group_id <> "\n" <> env.ndjson_payload)
      ffi_constant_time_eq(
        bit_array.from_string(string.lowercase(expected)),
        bit_array.from_string(string.lowercase(string.trim(env.signature_hex))),
      )
    }
    _, _ -> False
  }
}

fn compute_mac_hex(secret: String, message: String) -> String {
  let mac_bits =
    ffi_hmac_sha256_hex(
      bit_array.from_string(secret),
      bit_array.from_string(message),
    )
  case bit_array.to_string(mac_bits) {
    Ok(hex) -> hex
    Error(_) -> ""
  }
}
