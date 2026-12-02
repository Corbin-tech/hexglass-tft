-module(hexglass_crypto_ffi).
-export([hmac_sha256_hex/2, constant_time_eq/2]).

hmac_sha256_hex(SecretBin, PayloadBin) when is_binary(SecretBin), is_binary(PayloadBin) ->
    Mac = crypto:mac(hmac, sha256, SecretBin, PayloadBin),
    Hex = lists:flatten([io_lib:format("~2.16.0b", [B]) || <<B:8>> <= Mac]),
    list_to_binary(Hex).

constant_time_eq(A, B) when is_binary(A), is_binary(B), byte_size(A) =:= byte_size(B) ->
    crypto:hash_equals(A, B);
constant_time_eq(_, _) ->
    false.
