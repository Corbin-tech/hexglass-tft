-module(hexglass_crypto_ffi).
-export([hmac_sha256_hex/2, constant_time_eq/2, sha256_hex/1, hkdf_sha256_32/3, random_bytes/1, sha256/1]).

hmac_sha256_hex(SecretBin, PayloadBin) when is_binary(SecretBin), is_binary(PayloadBin) ->
    Mac = crypto:mac(hmac, sha256, SecretBin, PayloadBin),
    to_hex(Mac).

constant_time_eq(A, B) when is_binary(A), is_binary(B), byte_size(A) =:= byte_size(B) ->
    crypto:hash_equals(A, B);
constant_time_eq(_, _) ->
    false.

%% T-132: migration checksums.
sha256_hex(Bin) when is_binary(Bin) ->
    to_hex(crypto:hash(sha256, Bin)).

%% T-133: RFC 5869 HKDF-SHA256 with a 32-byte output (one expand block).
hkdf_sha256_32(Ikm, Salt, Info) when is_binary(Ikm), is_binary(Salt), is_binary(Info) ->
    Prk = crypto:mac(hmac, sha256, Salt, Ikm),
    crypto:mac(hmac, sha256, Prk, <<Info/binary, 1>>).

%% Cryptographically strong random bytes (PKCE verifiers).
random_bytes(N) when is_integer(N), N > 0 ->
    crypto:strong_rand_bytes(N).

sha256(Bin) when is_binary(Bin) ->
    crypto:hash(sha256, Bin).

to_hex(Bin) ->
    list_to_binary(lists:flatten([io_lib:format("~2.16.0b", [B]) || <<B:8>> <= Bin])).
