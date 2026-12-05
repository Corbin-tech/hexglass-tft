%% `/api/comps` memoization FFI: one public ETS table owned by a permanent
%% registered process so transient Mist HTTP request processes never destroy
%% the table on exit, and an atomic ETS counter for the generation (avoiding
%% persistent_term:put global GC sweeps on every write transaction).

-module(hexglass_cache_ffi).
-export([generation/0, bump_generation/0, cache_put/3, cache_get/1,
         cache_reset/0]).

-define(TABLE, hexglass_comps_cache).
-define(OWNER, hexglass_comps_cache_owner).
-define(GEN_KEY, '$hexglass_generation').
-define(MAX_ENTRIES, 256).

generation() ->
    ensure_table(),
    case ets:lookup(?TABLE, ?GEN_KEY) of
        [{?GEN_KEY, Gen}] -> Gen;
        [] -> 0
    end.

bump_generation() ->
    ensure_table(),
    _ = ets:update_counter(?TABLE, ?GEN_KEY, {2, 1}, {?GEN_KEY, 0}),
    nil.

cache_put(Key, Generation, Value) ->
    ensure_table(),
    %% Bound table size against arbitrary query parameter permutations.
    case ets:info(?TABLE, size) > ?MAX_ENTRIES of
        true ->
            Gen = generation(),
            true = ets:delete_all_objects(?TABLE),
            true = ets:insert(?TABLE, {?GEN_KEY, Gen});
        false ->
            ok
    end,
    true = ets:insert(?TABLE, {Key, Generation, Value}),
    nil.

cache_get(Key) ->
    ensure_table(),
    case ets:lookup(?TABLE, Key) of
        [{Key, Generation, Value}] -> {ok, {Generation, Value}};
        [] -> {error, nil}
    end.

cache_reset() ->
    ensure_table(),
    Gen = generation(),
    true = ets:delete_all_objects(?TABLE),
    true = ets:insert(?TABLE, {?GEN_KEY, Gen}),
    nil.

ensure_table() ->
    case ets:info(?TABLE) of
        undefined ->
            Self = self(),
            Ref = make_ref(),
            Pid = spawn(fun() -> owner_init(Self, Ref) end),
            Mon = monitor(process, Pid),
            receive
                {Ref, ready} ->
                    demonitor(Mon, [flush]),
                    ok;
                {'DOWN', Mon, process, Pid, _} ->
                    ok
            end;
        _ ->
            ok
    end.

owner_init(Caller, Ref) ->
    try register(?OWNER, self()) of
        true ->
            _ = ets:new(?TABLE, [named_table, public, set, {read_concurrency, true}]),
            Caller ! {Ref, ready},
            owner_loop()
    catch
        error:badarg ->
            %% Another caller raced us and won registration; wait briefly for table.
            wait_for_table(20),
            Caller ! {Ref, ready}
    end.

wait_for_table(0) -> ok;
wait_for_table(N) ->
    case ets:info(?TABLE) of
        undefined ->
            timer:sleep(1),
            wait_for_table(N - 1);
        _ -> ok
    end.

owner_loop() ->
    receive
        stop -> ok
    end.
