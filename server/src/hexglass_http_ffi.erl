-module(hexglass_http_ffi).
-export([get_env/1, http_get/3, http_send/5, now_unix/0, sync_start/1, sync_running/0, sync_last/0]).

%% Current unix time in seconds (used for sync-cache freshness stamps).
now_unix() ->
    erlang:system_time(second).

%% Reads an environment variable as a Gleam Result(String, Nil).
get_env(NameBin) ->
    Name = binary_to_list(NameBin),
    case os:getenv(Name) of
        false -> {error, nil};
        "" -> {error, nil};
        Val -> {ok, list_to_binary(Val)}
    end.

%% Performs an HTTPS/HTTP GET via Erlang OTP inets/httpc with custom headers.
%% Returns {ok, {StatusCode, RespHeadersList, BodyBinary}} | {error, ReasonBinary}.
http_get(UrlBin, HeadersList, TimeoutMs) ->
    _ = application:ensure_all_started(inets),
    _ = application:ensure_all_started(ssl),
    Url = binary_to_list(UrlBin),
    ErlHeaders = [{binary_to_list(K), binary_to_list(V)} || {K, V} <- HeadersList],
    HttpOpts = [{timeout, TimeoutMs}, {connect_timeout, 5000}],
    Opts = [{body_format, binary}],
    case httpc:request(get, {Url, ErlHeaders}, HttpOpts, Opts) of
        {ok, {{_HttpVer, Status, _Reason}, RespHeaders, Body}} ->
            NormHeaders = [{list_to_binary(string:lowercase(K)), list_to_binary(V)} || {K, V} <- RespHeaders],
            {ok, {Status, NormHeaders, Body}};
        {error, Reason} ->
            {error, list_to_binary(io_lib:format("~p", [Reason]))}
    end.

%% Sends a JSON request (POST / PATCH / GET) with the given headers and body.
%% HTTPS always verifies the peer certificate and hostname against the OS
%% trust store. Redirects are not followed.
%% Returns {ok, {StatusCode, BodyBinary}} | {error, ReasonBinary}.
http_send(MethodBin, UrlBin, HeadersList, Body, TimeoutMs) ->
    _ = application:ensure_all_started(inets),
    _ = application:ensure_all_started(ssl),
    Url = binary_to_list(UrlBin),
    ErlHeaders = [{binary_to_list(K), binary_to_list(V)} || {K, V} <- HeadersList],
    Method = case MethodBin of
        <<"POST">> -> post;
        <<"PATCH">> -> patch;
        <<"DELETE">> -> delete;
        _ -> get
    end,
    Request = case Method of
        get -> {Url, ErlHeaders};
        delete -> {Url, ErlHeaders};
        _ -> {Url, ErlHeaders, "application/json", Body}
    end,
    SslOpts = [{verify, verify_peer},
               {cacerts, public_key:cacerts_get()},
               {depth, 5},
               {customize_hostname_check,
                [{match_fun, public_key:pkix_verify_hostname_match_fun(https)}]}],
    HttpOpts = [{timeout, TimeoutMs}, {connect_timeout, 5000},
                {autoredirect, false}, {ssl, SslOpts}],
    try httpc:request(Method, Request, HttpOpts, [{body_format, binary}]) of
        {ok, {{_HttpVer, Status, _Reason}, _RespHeaders, RespBody}} ->
            {ok, {Status, RespBody}};
        {error, _Reason} ->
            {error, <<"network">>}
    catch
        _:_ -> {error, <<"network">>}
    end.


%% T-099: one background live-sync job at a time. register/2 is atomic, so
%% a second start fails with badarg and the waiting worker is killed before
%% it runs. The last result (a JSON binary) is kept in persistent_term.
sync_start(Run) ->
    Worker = spawn(fun() ->
        receive go -> ok end,
        Result = try Run()
                 catch Class:Reason ->
                     Escaped = escape_json(
                         list_to_binary(io_lib:format("~p:~p", [Class, Reason]))),
                     iolist_to_binary(io_lib:format(
                         "{\"status\":\"failed\",\"error\":\"~s\"}",
                         [Escaped]))
                 end,
        persistent_term:put(hexglass_sync_last, Result)
    end),
    try register(hexglass_sync, Worker) of
        true ->
            Worker ! go,
            {ok, erlang:system_time(millisecond)}
    catch
        error:badarg ->
            exit(Worker, kill),
            {error, nil}
    end.

sync_running() ->
    whereis(hexglass_sync) =/= undefined.

sync_last() ->
    case persistent_term:get(hexglass_sync_last, undefined) of
        undefined -> none;
        Bin -> {some, Bin}
    end.

%% A crashed sync job's `~p` reason can contain quotes, backslashes or
%% newlines; embedding it raw would corrupt the JSON status document that
%% `handle_sync_status` serves verbatim. Backslash is escaped first so the
%% introduced escapes are not double-escaped.
escape_json(Bin) ->
    Replacements = [{<<"\\">>, <<"\\\\">>},
                    {<<"\"">>, <<"\\\"">>},
                    {<<"\n">>, <<"\\n">>},
                    {<<"\r">>, <<"\\r">>},
                    {<<"\t">>, <<"\\t">>}],
    lists:foldl(fun({From, To}, Acc) ->
                        binary:replace(Acc, From, To, [global])
                end, Bin, Replacements).
