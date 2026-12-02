-module(hexglass_http_ffi).
-export([get_env/1, http_get/3]).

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
