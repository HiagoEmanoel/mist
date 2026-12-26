# @fish-lsp-disable 4004
function fish_prompt
    set -l pink f92672
    set -l green a6e22e
    set -l yellow e6db74
    set -l purple ae81ff
    set -l cyan 66d9ef
    set -l gray 75715e

    set -l lparts (mist_login -n "%u" "%h ")
    set_color $green
    printf '%s' "$lparts[1]"
    set_color $gray
    printf "@"
    set_color $cyan
    printf '%s' "$lparts[2]"

    set_color $yellow
    mist_pwd -p "%s %t%p%d"

    set_color $pink
    mist_git " [%R%r%C]" "%A%B"

    echo
    set_color $purple
    printf "λ "
    set_color normal
end

function fish_right_prompt
    set -l gray 75715e
    set -l orange fd971f

    echo -e "\e[1A"

    set_color $gray
    mist_info -m 1000 -s "" -e "[err:%c]" "%t %s"

    set_color $orange
    mist_date " %H:%m"

    echo -e "\e[1B"
    set_color normal
end
