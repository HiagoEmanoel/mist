# @fish-lsp-disable 4004
function fish_prompt
    set -l zen_gray 5f5f5f
    set -l zen_green 7f9f7f
    set -l zen_cyan 93e0e3
    set -l zen_white dcdccc
    set -l zen_red cc9393
    set -l zen_yellow e0cf9f

    set_color $zen_gray
    mist_line .

    set_color $zen_green
    mist_login "%s %u "

    set -l pparts (mist_pwd -n -p "%s %t%p" "%d ")
    set_color $zen_cyan -d
    printf '%s' "$pparts[1]"
    set_color -o $zen_white
    printf '%s' "$pparts[2]"

    set_color $zen_red
    mist_git "%R%r%C %A%B"

    set_color $zen_yellow
    mist_info -m 1000 -s "" -e " [%c]" " %t%s"

    set_color $zen_green
    printf "\n> "
    set_color normal
end
