import gleam/bit_array
import gleam/string

@external(erlang, "hexglass_crypto_ffi", "hmac_sha256_hex")
fn ffi_hmac_sha256_hex(secret: BitArray, payload: BitArray) -> BitArray

@external(erlang, "hexglass_crypto_ffi", "constant_time_eq")
fn ffi_constant_time_eq(a: BitArray, b: BitArray) -> Bool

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
