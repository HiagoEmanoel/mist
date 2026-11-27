# @fish-lsp-disable 4004 2003 3003 4006
if status is-interactive
    # Capture last command status and duration via Fish postexec event
    function __mist_info_trigger_postexec --on-event fish_postexec
        set -l last_status $status
        set -l cmd_duration $CMD_DURATION

        test -z "$cmd_duration"
        and set cmd_duration 0

        set -g __mist_info_data $last_status $cmd_duration
    end

    set -eg __mist_git_wt __mist_git_dir __mist_git_common __mist_git_key __mist_git_ref \
        __mist_git_head __mist_git_pwd __mist_git_pwd_mtime __mist_git_environment
    set -g __mist_git_status false false 0 0

    if ! set -q __mist_git_timeout
        set -g __mist_git_timeout 10
    end

    # Commands that never trigger a git status refresh
    set -g __mist_git_black_list \
        ls ll la pwd dir vdir du df string ps pstree kill \
        cat less more tail head bat glow peek fastfetch \
        find fd locate which whereis type grep ripgrep rg \
        whoami groups id uptime free top htop btm neofetch \
        history clear exit jobs fg bg alias export set math \
        apt pacman dnf pip npm rsync unzip tar zip 7z xdg-open \
        "[" _ and argparse begin break builtin case command \
        continue else end eval exec for function if not \
        or read return status switch test time while

    set -g __mist_git_subcmd_black_list \
        log reflog shortlog show-branch help status diff show \
        ls-files ls-tree count-objects grep annotate blame \
        verify-pack config rev-parse list

    function __mist_git_abspath --argument-names base name
        if string match -q '/*' -- "$name"
            path normalize -Z -- "$name"
        else
            path normalize -Z -- "$base/$name"
        end
    end

    function __mist_git_getdir
        set -eg __mist_git_wt __mist_git_dir __mist_git_common __mist_git_key
        set -l directory $PWD
        set -l ceilings $HOME $TERMUX__ROOTFS_DIR (string split : -- "$GIT_CEILING_DIRECTORIES")

        while true
            set -l gitdir "$directory/.git"
            if test -n "$GIT_DIR"
                set gitdir (__mist_git_abspath "$PWD" "$GIT_DIR" | string split0)
            else if test -f "$gitdir"
                set -l link
                read link <"$gitdir"
                if string match -q 'gitdir: *' -- "$link"
                    set gitdir (__mist_git_abspath "$directory" (string sub -s 9 -- "$link" | string collect) | string split0)
                end
            else if not test -d "$gitdir"
                set gitdir "$directory"
            end

            if test -f "$gitdir/HEAD"
                set -l common "$gitdir"
                if test -n "$GIT_COMMON_DIR"
                    set common (__mist_git_abspath "$PWD" "$GIT_COMMON_DIR" | string split0)
                else if test -f "$gitdir/commondir"
                    set -l link
                    read link <"$gitdir/commondir"
                    set common (__mist_git_abspath "$gitdir" "$link" | string split0)
                end

                if test -d "$common/objects"; or test -n "$GIT_OBJECT_DIRECTORY"
                    set -l worktree "$directory"
                    if test -n "$GIT_WORK_TREE"
                        set worktree (__mist_git_abspath "$PWD" "$GIT_WORK_TREE" | string split0)
                    else if test "$gitdir" = "$directory"
                        set worktree ''
                    else if not test -f "$gitdir/commondir"; and test -f "$common/config"
                        string match -iqr '^\s*bare\s*=\s*true\s*(?:[#;].*)?$' <"$common/config"; and set worktree ''
                    end

                    set -l index "$GIT_INDEX_FILE"
                    set -l objects "$GIT_OBJECT_DIRECTORY"
                    test -n "$index"; and set index (__mist_git_abspath "$PWD" "$index" | string split0)
                    test -n "$objects"; and set objects (__mist_git_abspath "$PWD" "$objects" | string split0)
                    set -g __mist_git_wt "$worktree"
                    set -g __mist_git_dir "$gitdir"
                    set -g __mist_git_common "$common"
                    set -g __mist_git_key (string join : (string escape --style=var -- \
                        "$worktree" "$gitdir" "$common" "$index" "$objects"))
                    return
                end
            end

            if test "$directory" = /; or test -n "$GIT_DIR"; or contains -- "$directory" $ceilings
                return
            end
            set directory (path dirname -Z -- "$directory" | string split0)
        end
    end

    function __mist_git_getref
        set -eg __mist_git_ref __mist_git_head
        test -n "$__mist_git_dir"; and test -f "$__mist_git_dir/HEAD"; or return

        set -l head
        read head <"$__mist_git_dir/HEAD"; or return
        set -l packed "$__mist_git_common/packed-refs"
        set -l hash
        set -l kind commit
        set -l name

        if string match -q 'ref: refs/*' -- "$head"
            set -l ref (string sub -s 6 -- "$head")
            set name (string replace -r '^refs/[^/]+/' '' -- "$ref")
            set kind branch
            string match -q 'refs/tags/*' -- "$ref"; and set kind tag
            if test -f "$__mist_git_common/$ref"
                read hash <"$__mist_git_common/$ref"
            else if test -f "$packed"
                set -l escaped (string escape --style=regex -- "$ref")
                set hash (string match -rg "^([[:xdigit:]]+) $escaped\$" <"$packed")[1]
            end
        else if string match -qr '^(?:[[:xdigit:]]{40}|[[:xdigit:]]{64})$' -- "$head"
            set hash "$head"
            if test -f "$packed"
                set -l match (string match -rg "^$hash refs/(tags|remotes)/(.+)\$" <"$packed")
                if set -q match[2]
                    set kind (string sub -e -1 -- "$match[1]")
                    set name "$match[2]"
                end
            end
            if test -z "$name"
                for remote in "$__mist_git_common"/refs/remotes/**
                    if test -f "$remote"; and string match -qx -- "$hash" <"$remote"
                        set name (string replace -- "$__mist_git_common/refs/remotes/" '' "$remote")
                        set kind remote
                        break
                    end
                end
            end
        else
            return
        end

        set -l short (string sub -l 7 -- "$hash")
        test -n "$short"; or set short 0000000
        test -n "$name"; or set name "$short"
        set -g __mist_git_ref "$kind" "$name" "$short"
        set -g __mist_git_head "$head" "$hash"
    end

    function __mist_git_process_data
        set -l dirty false
        set -l staged false
        set -l ahead 0
        set -l behind 0

        for line in $argv
            switch "$line"
                case '# branch.ab *'
                    set -l counts (string match -rg '^# branch\.ab \+(\d+) -(\d+)$' -- "$line")
                    if set -q counts[2]
                        set ahead "$counts[1]"
                        set behind "$counts[2]"
                    end
                case '1 *' '2 *' 'u *'
                    set -l fields (string split -m 2 ' ' -- "$line")
                    string match -qr '^[^.]' -- "$fields[2]"; and set staged true
                    string match -qr '^.[^.]' -- "$fields[2]"; and set dirty true
                case '? *'
                    set dirty true
            end
        end
        printf '%s\n' "$dirty" "$staged" "$ahead" "$behind"
    end

    function __mist_git_restore
        set -q __mist_git_ref[3]; and test -n "$__mist_git_wt"; or return

        set -l oid "$__mist_git_head[2]"
        test -n "$oid"; or set oid '(initial)'
        set -l prefix (string join ' ' -- "$__mist_git_key" $__mist_git_ref "$oid")
        set -l prefix (string escape --style=regex -- "$prefix")
        set -l entry (string match -rg "^$prefix (.*)\$" -- $__mist_git_cache_v2)[1]
        if test -n "$entry"
            set -l fields (string split ' ' -- "$entry")
            set -g __mist_git_status $fields[1..4]
            return 0
        end
        return 1
    end

    function __mist_git_release --argument-names lock token
        if test -n "$lock"; and test "$$lock[1][1]" = "$token"
            set -eU "$lock"
        end
    end

    function __mist_git_emitter
        set -q __mist_git_ref[3]; and test -n "$__mist_git_wt"; or return 0
        set -l now (path mtime -R /proc)
        test -n "$now"; or return

        if set -q __mist_git_request[1]
            set -l pending_lock "$__mist_git_request[1]"
            if test "$$pending_lock[1][1]" = "$__mist_git_request[2]"
                and test (math "$now - $__mist_git_request[3]") -lt "$__mist_git_timeout"
                set -g __mist_git_queued 1
                return
            end
            __mist_git_release $__mist_git_request[1..2]
            set -eg __mist_git_request
        end

        set -l lock "__mist_git_lock_v2_"(string escape --style=var -- "$__mist_git_key")
        if set -q $lock; and test (math "$now - "$$lock[1][2]) -lt "$__mist_git_timeout"
            set -eg __mist_git_request
            set -g __mist_git_waiting "$__mist_git_key"
            return
        end

        set -g __mist_git_sequence (math "0$__mist_git_sequence + 1")
        set -l token "$fish_pid:$__mist_git_sequence"
        set -U "$lock" "$token" "$now"
        set -g __mist_git_request "$lock" "$token" "$now" "$__mist_git_key" $__mist_git_ref $__mist_git_head
        set -eg __mist_git_queued __mist_git_waiting

        # The lock token ties the reply to the snapshot that started the worker.
        set -l fish (status fish-path)
        "$fish" --private -c '
            set -l lines (command git -C "$argv[4]" --git-dir="$argv[5]" --work-tree="$argv[6]" status --porcelain=v2 --branch 2>/dev/null)
            set -l result $status
            if test "$$argv[1][1]" = "$argv[2]"
                set -U $argv[3] "$argv[2]" "$result" $lines
            end
        ' "$lock" "$token" __mist_git_reply_$fish_pid "$PWD" "$__mist_git_dir" "$__mist_git_wt" >/dev/null 2>&1 &
        disown $last_pid 2>/dev/null; or true
    end

    function __mist_git_handler --on-variable __mist_git_reply_$fish_pid
        set -l reply "__mist_git_reply_$fish_pid"
        set -l data $$reply
        set -q data[2]; or return
        set -eU "$reply"

        set -l request $__mist_git_request
        test "$data[1]" = "$request[2]"; or return
        set -l lock "$request[1]"
        set -l owner "$$lock[1][1]"
        set -eg __mist_git_request
        __mist_git_release $request[1..2]

        if test "$data[2]" = 0; and test "$owner" = "$request[2]"
            set -l oid (string match -rg '^# branch\.oid (.*)$' -- $data[3..])[1]
            set -l head (string match -rg '^# branch\.head (.*)$' -- $data[3..])[1]
            set -l expected_oid "$request[9]"
            test -n "$expected_oid"; or set expected_oid '(initial)'
            set -l expected_head (string replace 'ref: refs/heads/' '' -- "$request[8]")
            string match -q 'ref: refs/heads/*' -- "$request[8]"; or set expected_head '(detached)'

            if test "$oid" = "$expected_oid"; and test "$head" = "$expected_head"
                set -l entry (string join ' ' -- $request[4..7] "$oid" (__mist_git_process_data $data[3..]) "$data[1]")
                set -l cache "$entry" (string match -v -- "$request[4] *" $__mist_git_cache_v2)
                set -U __mist_git_cache_v2 $cache[1..8]
            else if __mist_git_refresh
                set -g __mist_git_queued 1
            end
        end

        if set -q __mist_git_queued
            set -eg __mist_git_queued
            __mist_git_refresh
            __mist_git_emitter
        end
    end

    function __mist_git_sync_handler --on-variable __mist_git_cache_v2
        set -q __mist_git_key; or return
        if __mist_git_refresh; or __mist_git_restore
            commandline -f repaint
            if test "$__mist_git_waiting" = "$__mist_git_key"; and test -n "$__mist_git_key"
                __mist_git_emitter
            end
        end
    end

    function __mist_git_refresh
        set -l mtime (path mtime -- "$PWD")
        set -l environment (string join : (string escape --style=var -- "$GIT_DIR" "$GIT_WORK_TREE" \
            "$GIT_COMMON_DIR" "$GIT_INDEX_FILE" "$GIT_OBJECT_DIRECTORY" "$GIT_CEILING_DIRECTORIES"))
        set -l previous "$__mist_git_key" $__mist_git_head

        if test "$PWD" != "$__mist_git_pwd"; or test "$mtime" != "$__mist_git_pwd_mtime"
            or test "$environment" != "$__mist_git_environment"; or not test -f "$__mist_git_dir/HEAD"
            or test "$argv[1]" = force
            set -g __mist_git_pwd "$PWD"
            set -g __mist_git_pwd_mtime "$mtime"
            set -g __mist_git_environment "$environment"
            __mist_git_getdir
        end
        __mist_git_getref

        if test "$previous" != "$__mist_git_key $__mist_git_head"
            test "$__mist_git_waiting" = "$__mist_git_key"; or set -eg __mist_git_waiting
            set -g __mist_git_status false false 0 0
            __mist_git_restore
            return 0
        end
        return 1
    end

    function __mist_git_trigger_postexec --on-event fish_postexec
        set -l args (string match -rg '^\s*(\S+)(?:\s+(\S+))?' -- "$argv")
        set -l discovery
        if contains -- "$args[1]" git g; and test "$args[2]" = init
            set discovery force
        end
        if __mist_git_refresh $discovery
            __mist_git_emitter
            return
        end

        if not string match -qr '[>;|&\n]' -- "$argv"
            if contains -- "$args[1]" git g
                contains -- "$args[2]" $__mist_git_subcmd_black_list; and return
            else
                contains -- "$args[1]" $__mist_git_black_list; and return
            end
        end
        __mist_git_emitter
    end

    function __mist_git_cleaner --on-event fish_exit
        __mist_git_release $__mist_git_request[1..2]
        set -eU __mist_git_reply_$fish_pid
    end

    __mist_git_refresh
    __mist_git_emitter
end
