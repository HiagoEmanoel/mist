# @fish-lsp-disable 4004 2003
if status is-interactive
    set -g __mist_git_status false false 0 0
    set -q __mist_git_timeout; or set -g __mist_git_timeout 10

    set -g __mist_git_skip \
        ls ll la pwd dir vdir du df string ps pstree kill \
        cat less more tail head bat glow peek fastfetch \
        find fd locate which whereis type grep ripgrep rg \
        whoami groups id uptime free top htop btm neofetch \
        history clear exit jobs fg bg alias export set math \
        apt pacman dnf pip npm rsync \
        unzip tar zip 7z xdg-open open man tldr info \
        "[" _ and argparse begin break builtin case command \
        continue else end eval exec for function if not \
        or read return status switch test time while

    set -g __mist_git_skip_sub \
        log reflog shortlog show-branch help \
        status diff show ls-files ls-tree \
        count-objects grep annotate blame \
        verify-pack config rev-parse list

    function __mist_abspath --argument-names base name
        if string match -q '/*' -- "$name"
            path normalize -Z -- "$name"
        else
            path normalize -Z -- "$base/$name"
        end
    end

    function __mist_git_set_meta --argument-names wt dir common
        set -l idx "$GIT_INDEX_FILE"
        set -l obj "$GIT_OBJECT_DIRECTORY"
        test -n "$idx"; and set idx (__mist_abspath "$PWD" "$idx" | string split0)
        test -n "$obj"; and set obj (__mist_abspath "$PWD" "$obj" | string split0)

        set -g __mist_git_wt "$wt"
        set -g __mist_git_dir "$dir"
        set -g __mist_git_common "$common"
        set -g __mist_git_key (string join : (string escape --style=var -- \
            "$wt" "$dir" "$common" "$idx" "$obj"))
    end

    function __mist_git_getdir
        set -eg __mist_git_wt __mist_git_dir __mist_git_common __mist_git_key

        if test -z "$GIT_DIR" -a -z "$GIT_COMMON_DIR" -a -z "$GIT_WORK_TREE" \
                -a -d .git -a -f .git/HEAD -a -d .git/objects
            __mist_git_set_meta "$PWD" "$PWD/.git" "$PWD/.git"
            return
        end

        set -l cwd "$PWD"
        set -l ceilings $HOME $TERMUX__ROOTFS_DIR (string split : -- "$GIT_CEILING_DIRECTORIES")

        while true
            set -l dir "$cwd/.git"
            if test -n "$GIT_DIR"
                set dir (__mist_abspath "$PWD" "$GIT_DIR" | string split0)
            else if test -f "$dir"
                set -l link
                read link <"$dir"
                if string match -q 'gitdir: *' -- "$link"
                    set dir (__mist_abspath "$cwd" (string sub -s 9 -- "$link" | string collect) | string split0)
                end
            else if not test -d "$dir"
                set dir "$cwd"
            end

            if test -f "$dir/HEAD"
                set -l common "$dir"
                if test -n "$GIT_COMMON_DIR"
                    set common (__mist_abspath "$PWD" "$GIT_COMMON_DIR" | string split0)
                else if test -f "$dir/commondir"
                    set -l link
                    read link <"$dir/commondir"
                    set common (__mist_abspath "$dir" "$link" | string split0)
                end

                if test -d "$common/objects"; or test -n "$GIT_OBJECT_DIRECTORY"
                    set -l wt "$cwd"
                    if test -n "$GIT_WORK_TREE"
                        set wt (__mist_abspath "$PWD" "$GIT_WORK_TREE" | string split0)
                    else if test "$dir" = "$cwd"
                        set wt ''
                    else if not test -f "$dir/commondir"; and test -f "$common/config"
                        string match -iqr '^\s*bare\s*=\s*true\s*(?:[#;].*)?$' <"$common/config"; and set wt ''
                    end

                    __mist_git_set_meta "$wt" "$dir" "$common"
                    return
                end
            end

            if test "$cwd" = /; or test -n "$GIT_DIR"; or contains -- "$cwd" $ceilings
                return
            end
            set cwd (path dirname -Z -- "$cwd" | string split0)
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
                set -l esc (string escape --style=regex -- "$ref")
                set hash (string match -rg "^([[:xdigit:]]+) $esc\$" <"$packed")[1]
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
                    if test -f "$remote"; and string match -q -- "$hash" <"$remote"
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

    # Parse, shared cache, and asynchronous worker
    function __mist_git_parse
        set -l dirty false
        set -l staged false
        set -l ahead 0
        set -l behind 0

        for line in $argv
            switch "$line"
                case '# branch.ab *'
                    set -l ab (string match -rg '^\# branch\.ab \+(\d+) -(\d+)$' -- "$line")
                    if set -q ab[2]
                        set ahead $ab[1]
                        set behind $ab[2]
                    end
                case '1 *' '2 *'
                    set -l xy (string sub -s 3 -l 2 -- "$line")
                    test (string sub -l 1 -- "$xy") != '.'; and set staged true
                    test (string sub -s 2 -l 1 -- "$xy") != '.'; and set dirty true
                case 'u *' '? *'
                    set dirty true
            end
        end

        printf '%s\n' "$dirty" "$staged" "$ahead" "$behind"
    end

    function __mist_git_restore
        set -q __mist_git_ref[3]; or return 1
        set -l oid "$__mist_git_head[2]"
        test -n "$oid"; or set oid '(initial)'
        set -l prefix "$__mist_git_key $__mist_git_ref $oid "

        for entry in $__mist_git_cache
            if string match -q -- "$prefix*" "$entry"
                set -l fields (string split ' ' -- "$entry")
                set -l st $fields[6..9]
                if test "$__mist_git_status" != "$st"
                    set -g __mist_git_status $st
                    return 0
                end
                return 1
            end
        end
        return 1
    end

    function __mist_git_unlock --argument-names lock tok
        test -n "$lock"; or return
        set -l cur $$lock
        test "$cur[1]" = "$tok"; and set -eU "$lock"
    end

    function __mist_git_refresh --argument-names force
        set -l mtime (path mtime -- "$PWD" 2>/dev/null)
        set -l env "$GIT_DIR:$GIT_COMMON_DIR:$GIT_WORK_TREE:$GIT_INDEX_FILE:$GIT_OBJECT_DIRECTORY"
        set -l prev_key "$__mist_git_key"
        set -l prev_head "$__mist_git_head"

        if test "$force" = force -o "$PWD" != "$__mist_git_pwd" -o "$mtime" != "$__mist_git_mtime" \
                -o "$env" != "$__mist_git_env" -o \( -n "$__mist_git_dir" -a ! -f "$__mist_git_dir/HEAD" \)
            set -g __mist_git_pwd "$PWD"
            set -g __mist_git_mtime "$mtime"
            set -g __mist_git_env "$env"
            __mist_git_getdir
        end

        __mist_git_getref

        if test "$__mist_git_key" != "$prev_key" -o "$__mist_git_head" != "$prev_head"
            test "$__mist_git_wait" != "$__mist_git_key"; and set -eg __mist_git_wait
            set -g __mist_git_status false false 0 0
            __mist_git_restore
            return 0
        end
        return 1
    end

    function __mist_git_emit
        set -q __mist_git_ref[3]; and test -n "$__mist_git_wt"; or return 0
        set -l now (path mtime -R /proc); or return 0

        if set -q __mist_git_req[1]
            set -l cur $$__mist_git_req[1]
            if test "$cur[1]" = "$__mist_git_req[2]" \
                    -a (math "$now - $__mist_git_req[3]") -lt "$__mist_git_timeout"
                set -g __mist_git_queued 1
                return
            end
            __mist_git_unlock $__mist_git_req[1..2]
            set -eg __mist_git_req
        end

        set -l lock "__mist_git_lock_"(string escape --style=var -- "$__mist_git_key")
        set -l held $$lock
        if set -q held[2]; and test (math "$now - $held[2]") -lt "$__mist_git_timeout"
            set -g __mist_git_wait "$__mist_git_key"
            return
        end

        set -g __mist_git_seq (math "0$__mist_git_seq + 1")
        set -l tok "$fish_pid:$__mist_git_seq"
        set -U "$lock" "$tok" "$now"
        set -g __mist_git_req "$lock" "$tok" "$now" "$__mist_git_key" $__mist_git_ref $__mist_git_head
        set -eg __mist_git_queued __mist_git_wait

        set -l fish (status fish-path)
        "$fish" --private -c '
            set -l out (command git -C "$argv[4]" --git-dir="$argv[5]" --work-tree="$argv[6]" status --porcelain=v2 --branch 2>/dev/null)
            set -l rc $status
            # Aborta se o shell pai morreu ou perdeu o lock
            test -d "/proc/$argv[7]"; or exit 0
            set -l cur $$argv[1]
            if test "$cur[1]" = "$argv[2]"
                set -U $argv[3] "$argv[2]" "$rc" $out
            end
        ' "$lock" "$tok" "__mist_git_reply_$fish_pid" "$PWD" "$__mist_git_dir" "$__mist_git_wt" "$fish_pid" >/dev/null 2>&1 &
        disown $last_pid 2>/dev/null; or true
    end

    function __mist_git_reply --on-variable __mist_git_reply_$fish_pid
        set -l var "__mist_git_reply_$fish_pid"
        set -l data $$var
        set -q data[2]; or return
        set -eU "$var"

        set -l req $__mist_git_req
        test "$data[1]" = "$req[2]"; or return

        set -l cur $$req[1]
        set -eg __mist_git_req
        __mist_git_unlock $req[1..2]

        if test "$data[2]" = 0 -a "$cur[1]" = "$req[2]"
            set -l oid (string match -rg '^# branch\.oid (.*)$' -- $data[3..])[1]
            set -l head (string match -rg '^# branch\.head (.*)$' -- $data[3..])[1]
            set -l want_oid "$req[9]"
            test -n "$want_oid"; or set want_oid '(initial)'
            set -l want_head (string replace 'ref: refs/heads/' '' -- "$req[8]")
            string match -q 'ref: refs/heads/*' -- "$req[8]"; or set want_head '(detached)'

            if test "$oid" = "$want_oid" -a "$head" = "$want_head"
                set -l entry (string join ' ' -- $req[4..7] "$oid" (__mist_git_parse $data[3..]) "$data[1]")
                set -l cache "$entry" (string match -v -- "$req[4] *" $__mist_git_cache)
                set -U __mist_git_cache $cache[1..8]
            else if __mist_git_refresh
                set -g __mist_git_queued 1
            end
        end

        if set -q __mist_git_queued
            set -eg __mist_git_queued
            __mist_git_refresh
            __mist_git_emit
        end
    end

    function __mist_git_sync --on-variable __mist_git_cache
        set -l changed 0
        __mist_git_refresh; and set changed 1
        __mist_git_restore; and set changed 1
        test "$changed" = 1; and commandline -f repaint

        if test "$__mist_git_wait" = "$__mist_git_key"
            __mist_git_emit
        end
    end

    function __mist_git_postexec --on-event fish_postexec
        set -l args (string match -ra '\S+' -- "$argv[1]")
        set -l force ''
        if test "$args[1]" = git -o "$args[1]" = g
            test "$args[2]" = init; and set force force
        end

        if __mist_git_refresh "$force"
            __mist_git_emit
            return
        end

        test -n "$__mist_git_wt"; or return
        test -n "$args[1]"; or return

        if not string match -rq '[>;|&(\n]' -- "$argv[1]"
            if test "$args[1]" = git -o "$args[1]" = g
                contains -- "$args[2]" $__mist_git_skip_sub; and return
            else
                contains -- "$args[1]" $__mist_git_skip; and return
            end
        end

        __mist_git_emit
    end

    # --- End of the git block ---

    function __mist_info_postexec --on-event fish_postexec
        set -g __mist_info_data $status $CMD_DURATION
    end

    # Live sessions and orphan GC (batch path filter)
    function __mist_gc_orphans
        set -l alive $argv

        for var in (set -nU | string match '__mist_git_reply_*')
            set -l pid (string replace '__mist_git_reply_' '' -- "$var")
            contains -- "$pid" $alive; or set -eU "$var"
        end

        for var in (set -nU | string match '__mist_git_lock_*')
            set -l data $$var
            set -l pid (string split -m 1 : -- "$data[1]")[1]
            contains -- "$pid" $alive; or set -eU "$var"
        end
    end

    function __mist_shells_gc
        set -l candidates
        for pid in (string match -r '^[0-9]+$' -- $__mist_shells)
            contains -- "$pid" $candidates; and continue
            set -a candidates "$pid"
        end

        set -l alive
        for comm in (path filter /proc/$candidates/comm)
            if string match -q 'fish*' <"$comm"
                set -a alive (string match -rg '^/proc/([0-9]+)/comm$' -- "$comm")
            end
        end

        printf '%s\n' $alive
    end

    function __mist_shells_sync --argument-names mode
        set -l alive (__mist_shells_gc)
        set -l died false
        test (count $alive) -lt (count $__mist_shells)
        and set died true

        if test "$mode" = leave
            set -l idx (contains -i -- "$fish_pid" $alive)
            test -n "$idx"; and set -e alive[$idx]
        else
            contains -- "$fish_pid" $alive
            or set -a alive "$fish_pid"
        end

        if test "$alive" != "$__mist_shells"
            if set -q alive[1]
                set -U __mist_shells $alive
            else
                set -eU __mist_shells
            end
        end

        # Scans for orphans at boot or when a PID has actually died
        if test "$died" = true -o "$mode" = init
            __mist_gc_orphans $alive
        end
    end

    function __mist_shells_watch --on-variable __mist_shells
        test "$__mist_is_about_to_exit" = true
        and return

        if test "$__mist_info_widget_using_shells" = true
            commandline -f repaint
        end

        contains -- "$fish_pid" $__mist_shells
        or __mist_shells_sync
    end

    function __mist_exit_clean --on-event fish_exit
        __mist_git_unlock $__mist_git_req[1..2]
        set -eU "__mist_git_reply_$fish_pid"
        set -g __mist_is_about_to_exit true
        __mist_shells_sync leave
    end

    __mist_shells_sync init
    __mist_git_refresh
    __mist_git_emit

end
