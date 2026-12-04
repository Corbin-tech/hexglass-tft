-module(hexglass_fs_ffi).
-export([ensure_dir/1, list_names/1, delete_file/1]).

%% T-132: small filesystem helpers for database backups. Names are binaries.

ensure_dir(Dir) when is_binary(Dir) ->
    case filelib:ensure_path(Dir) of
        ok -> {ok, nil};
        {error, Reason} -> {error, atom_to_binary(Reason)}
    end.

list_names(Dir) when is_binary(Dir) ->
    case file:list_dir(Dir) of
        {ok, Names} -> {ok, [unicode:characters_to_binary(N) || N <- Names]};
        {error, Reason} -> {error, atom_to_binary(Reason)}
    end.

delete_file(Path) when is_binary(Path) ->
    case file:delete(Path) of
        ok -> {ok, nil};
        {error, enoent} -> {ok, nil};
        {error, Reason} -> {error, atom_to_binary(Reason)}
    end.
