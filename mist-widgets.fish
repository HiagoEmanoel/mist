# @fish-lsp-disable 4004 2003
if status is-interactive
    set -e __mist_pwd_cache __mist_git_ref_date __mist_git_status_cache __mist_login_cache __mist_login_extra

    function mist_login
        set -l cache_key (string join . -- (string escape --style=var -- "$USER" "$hostname" \
            "$__mist_login_distrosym" "$__mist_login_extra" $argv))
        set -l options h/help n/newline
        argparse $options -- $argv
        or return

        if set -q _flag_h
            printf "%b\n" \
                "Usage: $__mist_h_cmd""mist_login$__mist_h_rst [OPTIONS] [FORMAT]" \
                "" \
                "$__mist_h_hdr""Options:$__mist_h_rst" \
                "  $__mist_h_opt-h, --help$__mist_h_rst     Show this help message" \
                "  $__mist_h_opt-n, --newline$__mist_h_rst  Print with newline" \
                "" \
                "$__mist_h_hdr""Format Specifiers:$__mist_h_rst" \
                "  $__mist_h_spec%u$__mist_h_rst  User name" \
                "  $__mist_h_spec%h$__mist_h_rst  Hostname" \
                "  $__mist_h_spec%s$__mist_h_rst  The distro symbol" \
                "  $__mist_h_spec%e$__mist_h_rst  Extra runtime (docker/udocker/proot/...)" \
                "  $__mist_h_spec%%$__mist_h_rst  Just a %"
            return
        end

        if test "$cache_key" = "$__mist_login_cache[1]"
            set -l output $__mist_login_cache[2..]

            set -q _flag_n
            and printf "%b\n" $output
            or printf "%b" "$output"

            return
        end

        set -l output
        test -n "$argv"
        and set output $argv
        or set output "[%s] %h@%u"

        set output (string replace -ra -- "(?<!%)%h" "$hostname" $output)
        set output (string replace -ra -- "(?<!%)%u" "$USER" $output)
        set output (string replace -ra -- "(?<!%)%s" "$__mist_login_distrosym" $output)
        set output (string replace -ra -- "(?<!%)%e" "$__mist_login_extra" $output)

        set output (string replace -ra -- '%(%+)' '$1' $output)

        set -g __mist_login_cache "$cache_key" $output

        set -q _flag_n
        and printf "%b\n" $output
        or printf "%b" "$output"
    end

    if test -z "$__mist_login_distrosym"
        set -f raw_list \
            "
        alpine               
        amazon               
        android              
        arch                 
        artix                
        centos               
        debian               
        deepin               
        devuan               
        elementary           
        endeavouros          
        endless              
        fedora               
        freebsd              
        gentoo               
        guix                 
        kali                 
        linuxmint            
        mageia               
        magpie               
        manjaro              
        nixos                
        openbsd              
        opensuse             
        opensuse-leap        
        opensuse-tumbleweed  
        parrot               
        parabola             
        pop                  
        puresos              
        raspbian             
        rhel                 
        rocky                
        sabayon              
        slackware            
        solus                
        ubuntu               
        void                 
        zorin                
        "
        set -l namelist (string match -ra '\w+' $raw_list)
        set -l symbolist (string match -ra '[^\w\s]' $raw_list)
        set -l distro

        if test -f /etc/os-release
            set distro (string match -rg '^ID=(\w+)' < /etc/os-release)
        else if test -n "$ANDROID_ROOT"
            set distro android
        end

        set -l distrosym
        if test -n "$distro"
            set -f index (contains -i -- $distro $namelist)

            if test -n "$index"
                set distrosym $symbolist[$index]
            else
                set distrosym 
            end
        else
            set distrosym 
        end

        # Extra runtime context from env vars only (no external procs)
        set -l extra
        if set -q container
            set extra $container
        else if set -q UDOCKER_DIR
            set extra udocker
        else if set -q PROOT_TMP_DIR; or set -q PROOT_NO_SECCOMP; or set -q PROOT
            set extra proot
        end

        set -U __mist_login_distrosym $distrosym
        set -U __mist_login_extra $extra
    end

    function mist_git
        set -l cache_key (string join . -- (string escape --style=var -- $__mist_git_ref $__mist_git_status $argv))
        set -l options h/help b/branch= c/commit= r/remote= t/tag= d/dirty= s/staging= a/ahead= i/behind= n/newline
        argparse $options -- $argv
        or return

        if set -q _flag_h
            printf "%b\n" \
                "Usage: $__mist_h_cmd""mist_git$__mist_h_rst [OPTIONS] [FORMAT]..." \
                "" \
                "Prints git status information. Use -n to print each format argument on a new line." \
                "" \
                "$__mist_h_hdr""Options:$__mist_h_rst" \
                "  $__mist_h_opt-h, --help$__mist_h_rst  Show this help message and exit" \
                "  $__mist_h_opt-b, --branch=STR$__mist_h_rst  Branch symbol  (default: \"\")" \
                "  $__mist_h_opt-c, --commit=STR$__mist_h_rst  Commit symbol  (default: \"\")" \
                "  $__mist_h_opt-r, --remote=STR$__mist_h_rst  Remote symbol  (default: \"\")" \
                "  $__mist_h_opt-t, --tag=STR$__mist_h_rst  Tag symbol     (default: \"󰓹\")" \
                "  $__mist_h_opt-d, --dirty=STR$__mist_h_rst  Dirty symbol   (default: \"+\")" \
                "  $__mist_h_opt-s, --staging=STR$__mist_h_rst  Staging symbol (default: \"*\")" \
                "  $__mist_h_opt-a, --ahead=STR$__mist_h_rst  Ahead symbol   (default: \"↑\")" \
                "  $__mist_h_opt-i, --behind=STR$__mist_h_rst  Behind symbol  (default: \"↓\")" \
                "  $__mist_h_opt-n, --newline$__mist_h_rst  Print each format argument on a new line" \
                "" \
                "$__mist_h_hdr""Format Specifiers:$__mist_h_rst" \
                "  $__mist_h_spec%R$__mist_h_rst  Reference symbol (branch/tag/commit/remote)" \
                "  $__mist_h_spec%r$__mist_h_rst  Reference name (e.g., 'main' or 'v1.0')" \
                "  $__mist_h_spec%h$__mist_h_rst  Short commit hash" \
                "  $__mist_h_spec%t$__mist_h_rst  Type of the current reference" \
                "  $__mist_h_spec%a$__mist_h_rst  Number of commits ahead of remote" \
                "  $__mist_h_spec%b$__mist_h_rst  Number of commits behind remote" \
                "  $__mist_h_spec%A$__mist_h_rst  Symbol for ahead (only shows if %a > 0)" \
                "  $__mist_h_spec%B$__mist_h_rst  Symbol for 'behind' (only shows if %b > 0)" \
                "  $__mist_h_spec%D$__mist_h_rst  Dirty symbol (shows if there are staged or unstaged changes)" \
                "  $__mist_h_spec%S$__mist_h_rst  Staging symbol (shows if there are staged changes)" \
                "  $__mist_h_spec%C$__mist_h_rst  Smart Change: uses \e[3mStaging\e[0m symbol if everything is staged," \
                "      otherwise uses the \e[3mDirty\e[0m symbol." \
                "  $__mist_h_spec%%$__mist_h_rst  Escape character" \
                "" \
                "$__mist_h_hdr""Example:$__mist_h_rst" \
                "  $__mist_h_spec\$$__mist_h_rst mist_git \"%R%r\" \" State: %C\"" \
                "$__mist_h_hdr""Output:$__mist_h_rst" \
                "  main State: +" \
                "$__mist_h_hdr""Default:$__mist_h_rst \"[%R%r%C] %A%B\""
            return
        end

        set -q __mist_git_ref[3] __mist_git_status[4]; or return 0
        if test "$__mist_git_prompt_cache[1]" = "$cache_key"
            set -l output $__mist_git_prompt_cache[2..]

            set -q _flag_n
            and printf "%b\n" $output
            or printf "%b" "$output"
            return
        end

        set -l formats $argv
        set -q formats[1]; or set formats '[%R%r%C]' '%A%B'

        set -l kind "$__mist_git_ref[1]"
        set -l icons    󰓹
        set -l custom "$_flag_commit" "$_flag_branch" "$_flag_remote" "$_flag_tag"
        set -l icon
        if set -l index (contains -i -- "$kind" commit branch remote tag)
            set icon "$custom[$index]"
            test -n "$icon"; or set icon "$icons[$index]"
        end

        set -l ahead "$__mist_git_status[3]"
        set -l behind "$__mist_git_status[4]"
        set -l ahead_icon
        set -l behind_icon
        set -l dirty_icon
        set -l staging_icon
        if test "$ahead" -gt 0
            set -q _flag_ahead; and set ahead_icon "$_flag_ahead"; or set ahead_icon ↑
        end
        if test "$behind" -gt 0
            set -q _flag_behind; and set behind_icon "$_flag_behind"; or set behind_icon ↓
        end
        if contains -- true $__mist_git_status[1..2]
            set -q _flag_dirty; and set dirty_icon "$_flag_dirty"; or set dirty_icon +
        end
        if test "$__mist_git_status[2]" = true
            set -q _flag_staging; and set staging_icon "$_flag_staging"; or set staging_icon '*'
        end
        set -l change_icon "$dirty_icon"
        if test "$__mist_git_status[1]" = false; and test "$__mist_git_status[2]" = true
            set change_icon "$staging_icon"
        end

        set -l keys %R %r %h %t %a %b %A %B %D %S %C
        set -l values "$icon" "$__mist_git_ref[2]" "$__mist_git_ref[3]" "$kind" "$ahead" "$behind" \
            "$ahead_icon" "$behind_icon" "$dirty_icon" "$staging_icon" "$change_icon"
        set -l output
        for format in $formats
            set -l tokens (string replace -ra -- '%%|%[RrhtabABDSC]|[^%]+|%' '$0\x00' "$format" | string split0)
            # string replace adds a final newline after the NUL-delimited tokens.
            set -e tokens[-1]
            set -l rendered
            set -l has_field
            set -l has_value
            for token in $tokens
                if test "$token" = %%
                    set rendered "$rendered%"
                    set has_value 1
                else if set -l index (contains -i -- "$token" $keys)
                    set -l value "$values[$index]"
                    set rendered "$rendered$value"
                    set has_field 1
                    test -n "$value"; and set has_value 1
                else
                    set rendered "$rendered$token"
                end
            end
            if set -q has_field[1]; and not set -q has_value[1]
                set rendered ''
            end
            set -a output "$rendered"
        end

        set -g __mist_git_prompt_cache "$cache_key" $output

        set -q _flag_n
        and printf "%b\n" $output
        or printf "%b" "$output"
    end

    function mist_pwd
        set -l cache_key (string join . -- (string escape --style=var -- "$PWD" "$HOME" $argv))
        set -l options h/help H/homesym= F/foldersym= s/separator= T/no-tilde m/max-size= p/fish-parent n/newline
        argparse $options -- $argv
        or return

        if set -q _flag_h
            printf "%b\n" \
                "Usage: $__mist_h_cmd""mist_pwd$__mist_h_rst [OPTIONS] [FORMAT] ..." \
                "" \
                "$__mist_h_hdr""Options:$__mist_h_rst" \
                "  $__mist_h_opt-h, --help$__mist_h_rst  Show this help message and exit" \
                "  $__mist_h_opt-H, --homesym=STR$__mist_h_rst  Symbol for home folder (default: \"󰋜\")" \
                "  $__mist_h_opt-F, --foldersym=STR$__mist_h_rst  Symbol for generic folders (default: \"󰝰\")" \
                "  $__mist_h_opt-s, --separator=STR$__mist_h_rst  Symbol for directory separation (default: \"/\")" \
                "  $__mist_h_opt-T, --no-tilde$__mist_h_rst  Use the home directory name instead of '~'" \
                "  $__mist_h_opt-m, --max-size=N$__mist_h_rst  Max length of path before shortening (default: 30)" \
                "  $__mist_h_opt-p, --fish-parent$__mist_h_rst  Shorten parent directories Fish-style (e.g. ~/D/P/mist)" \
                "  $__mist_h_opt-n, --newline$__mist_h_rst  Print each output on a new line" \
                "" \
                "$__mist_h_hdr""Format Specifiers:$__mist_h_rst" \
                "  $__mist_h_spec%s$__mist_h_rst  Context symbol (Home / Generic)" \
                "  $__mist_h_spec%t$__mist_h_rst  The home name or tilde (~)" \
                "  $__mist_h_spec%p$__mist_h_rst  Parent path (relative to home if applicable)" \
                "  $__mist_h_spec%d$__mist_h_rst  Current directory name" \
                "" \
                "$__mist_h_hdr""Examples:$__mist_h_rst" \
                "  \$ mist_pwd \"%s %t%p%d\"                   $__mist_h_rst# Standard look$__mist_h_rst" \
                "  ~/mist/tools" \
                "  \$ mist_pwd -p \"%t%p%d\"                   $__mist_h_rst# Fish-style parent shortening$__mist_h_rst" \
                "  ~/m/tools" \
                "  \$ mist_pwd -s \" > \" \"%p$__mist_h_spec%d$__mist_h_rst\"               $__mist_h_rst# Arrow separated path$__mist_h_rst" \
                "  > mist > tools"
            return
        end

        if test "$cache_key" = "$__mist_pwd_cache[1]"
            set -l output $__mist_pwd_cache[2..]

            set -q _flag_n
            and printf "%b\n" $output
            or printf "%b" "$output"

            return
        end

        set -l homesym "󰋜"
        set -q _flag_H
        and set homesym $_flag_H

        set -l foldersym
        set -q _flag_F
        and set foldersym $_flag_F
        or set foldersym "󰝰"

        set -l separator
        set -q _flag_s
        and set separator $_flag_s
        or set separator /

        set -l tilde
        set -q _flag_T
        and set tilde (path basename "$HOME")
        or set tilde '~'

        set -l symbol
        set -l dirpath ""
        set -l dirname ""

        # Special-case root directory display
        if test "$PWD" = /
            set symbol "$foldersym"
            set tilde ""
            set dirpath ""
            set dirname /
        else if test "$HOME" = "$PWD"
            set symbol "$homesym"
            set dirname ""
            set dirpath ""
        else
            set -l homepath (string escape --style=regex -- "$HOME")
            set -l maxsize_total 30
            set -q _flag_m
            and set maxsize_total $_flag_m

            if string match -rq "^$homepath/" "$PWD"
                set symbol "$foldersym"
                set dirpath (string match -rg -- "^$homepath(.*?)[^/]*\$" "$PWD")
                set dirname (path basename "$PWD")

                if set -q _flag_p
                    set -l parts (string split -n / -- "$dirpath")
                    set -l short_parts
                    for part in $parts
                        if string match -q '.*' -- "$part"
                            set -a short_parts (string sub -l 2 -- "$part")
                        else
                            set -a short_parts (string sub -l 1 -- "$part")
                        end
                    end
                    if test -n "$short_parts"
                        set dirpath / (string join / -- $short_parts) /
                    else
                        set dirpath /
                    end
                else
                    set -l maxsize (math $maxsize_total - (string length "$dirname"))
                    test $maxsize -lt 0
                    and set maxsize 0

                    set -l cutpath (string sub -s -$maxsize -- (string replace -- / "$separator" "$dirpath"))
                    set -l maxdirs (count (string match -ra -- (string escape --style=regex -- "$separator") "$cutpath"))

                    if test "$maxdirs" = 0
                        if test "$dirpath" != /
                            set dirpath /…/
                        end
                        set dirname (string shorten -l -m $maxsize_total "$dirname")
                    else
                        set dirpath (string replace -r -- "(^/)?.+((?:/[^/]+){$maxdirs}/\$)" '$1…$2' "$dirpath")
                    end
                end
            else
                set tilde ""
                set symbol "$foldersym"
                set dirpath (path dirname "$PWD")
                set dirname (path basename "$PWD")

                if test "$dirpath" = /
                    set dirpath /
                else if set -q _flag_p
                    set -l parts (string split -n / -- "$dirpath")
                    set -l short_parts
                    for part in $parts
                        if string match -q '.*' -- "$part"
                            set -a short_parts (string sub -l 2 -- "$part")
                        else
                            set -a short_parts (string sub -l 1 -- "$part")
                        end
                    end
                    set dirpath / (string join / -- $short_parts) /
                else
                    set -l maxsize (math $maxsize_total - (string length "$dirname"))
                    test $maxsize -lt 0
                    and set maxsize 0

                    set -l cutpath (string sub -s -$maxsize -- (string replace -- / "$separator" "$dirpath"))
                    set -l maxdirs (count (string match -ra -- (string escape --style=regex -- "$separator") "$cutpath"))

                    if test "$maxdirs" = 0
                        set dirpath …/
                        set dirname (string shorten -l -m $maxsize_total "$dirname")
                    else
                        set dirpath (string replace -r -- ".+((?:/[^/]+){$maxdirs}\$)" '…$1' "$dirpath")/
                    end
                end
            end
        end

        if test "$separator" != / -a -n "$dirpath"
            set dirpath (string replace -a -- / "$separator" "$dirpath")
        end

        set -l output
        test -n "$argv"
        and set output $argv
        or set output "%s %t%p%d"

        set output (string replace -a -- "%s" "$symbol" $output)
        set output (string replace -a -- "%p" "$dirpath" $output)
        set output (string replace -a -- "%d" "$dirname" $output)
        set output (string replace -a -- "%t" "$tilde" $output)

        set -g __mist_pwd_cache "$cache_key" $output

        set -q _flag_n
        and printf "%b\n" $output
        or printf "%b" "$output"
    end
end
