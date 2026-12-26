# @fish-lsp-disable 4004
function fish_prompt
    set -l orange DC884C
    set -l gold eec667
    set -l terracotta e06c75
    set -l bronze C98936
    set -l gray 6b737f

    set_color $orange
    mist_login "╭─(%s %u)"

    set -l pparts (mist_pwd -n " %s %t%p" %d)
    set_color $gold
    printf '%s' "$pparts[1]"
    set_color -o
    printf '%s' "$pparts[2]"

    set -l gparts (mist_git -n %R%r %C " %A%B")
    set_color normal

    if test -n "$gparts[1]"
        set_color $gold
        printf " ~> "
    end

    set_color $terracotta
    printf '%s' "$gparts[1]"
    set_color $gray
    printf '%s' "$gparts[2]"
    set_color $bronze
    printf '%s' "$gparts[3]"

    echo
    set_color $orange
    printf "╰─🍁 "
    set_color normal
end

function fish_right_prompt
    set -l gold eec667
    set -l gray 6b737f
    set -l leaf_green 97BE5A
    set -l maple_red e64848
    set -l harvest 4A7096
    set -l sun f39c12

    echo -e "\e[1A"

    set -l iparts (mist_info -n -m 200 -s "•󰄬 " -f "•? " -i "•✗ " -e "•✗ [%c]" "%c" "%s %t ")
    if test "$iparts[1]" = 0
        set_color -o $leaf_green
    else if test "$iparts[1]" = 127
        set_color -o $gold
    else
        set_color -o $maple_red
    end
    printf '%s' "$iparts[2]"

    set_color normal
    set -l dparts (mist_date -n "%H:%m " "%I")
    set_color $gray
    printf '%s' "$dparts[1]"

    switch "$dparts[2]"
        case PM
            set_color -o $harvest
            printf 󰖔
        case AM
            set_color -o $sun
            printf 󰖨
    end
    set_color normal

    echo -e "\e[1B"
end
