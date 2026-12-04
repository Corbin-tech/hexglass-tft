%% `/api/comps` memoization FFI: one public ETS table for encoded payloads
%% plus a persistent_term generation counter. Every successful write
%% transaction bumps the generation, so a cached payload can never outlive
%% the data it was computed from: entries store the generation that was
%% current *before* the fetch, so a concurrent write during the fetch still
%% invalidates it on the next read.

-module(hexglass_cache_ffi).
-export([generation/0, bump_generation/0, cache_put/3, cache_get/1,
         cache_reset/0]).

generation() ->
    persistent_term:get({?MODULE, generation}, 0).

bump_generation() ->
    persistent_term:put({?MODULE, generation}, generation() + 1),
    nil.

cache_put(Key, Generation, Value) ->
    ensure_table(),
    true = ets:insert(hexglass_comps_cache, {Key, Generation, Value}),
    nil.

cache_get(Key) ->
    ensure_table(),
    case ets:lookup(hexglass_comps_cache, Key) of
        [{Key, Generation, Value}] -> {ok, {Generation, Value}};
        [] -> {error, nil}
    end.

cache_reset() ->
    ensure_table(),
    true = ets:delete_all_objects(hexglass_comps_cache),
    nil.

ensure_table() ->
    case ets:info(hexglass_comps_cache) of
        undefined ->
            _ = ets:new(hexglass_comps_cache,
                        [named_table, public, set, {read_concurrency, true}]),
            ok;
        _ ->
            ok
    end.
