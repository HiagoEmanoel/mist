# @fish-lsp-disable 4004
function fish_prompt
    set -l orange DC884C
    set -l gold eec667
    set -l terracotta e06c75
    set -l bronze C98936
    set -l gray 6b737f

    # User and host login info
    set_color $orange
    mist_login "╭─(%s %u)"

    # Current working directory path 
    set -l pparts (mist_pwd -n " %s %t%p" %d)
    set_color $gold
    printf '%s' "$pparts[1]"

    # Highlighted current folder 
    set_color -o
    printf '%s' "$pparts[2]"

    set -l gparts (mist_git -n %R%r %C " %A%B")

    set_color normal

    if test -n "$gparts[1]"
        set_color $gold
        printf " ~> "
    end

    # Reference 
    set_color $terracotta
    printf '%s' "$gparts[1]"

    # Dirty/Staging indicator 
    set_color $gray
    printf '%s' "$gparts[2]"

    # Remote diverge indicator 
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

    # Move cursor up
    echo -e "\e[1A"

    # Exit status and duration (show %t only if command took > 200ms)
    set -l raw_status (mist_info "%c")
    if test "$raw_status" = 0
        set_color -o $leaf_green
    else if test "$raw_status" = 127
        set_color -o $gold
    else
        set_color -o $maple_red
    end

    mist_info -m 200 -s "•󰄬 " -f "•? " -i "•✗ " -e "•✗ [%c]" "%s %t "
    set_color normal

    # Clock
    set_color $gray
    mist_date "%H:%m "
    set_color normal

    switch (mist_date "%I")
        case PM
            set_color -o $harvest
            printf 󰖔
            set_color normal
        case AM
            set_color -o $sun
            printf 󰖨
            set_color normal
    end

    # Move cursor down
    echo -e "\e[1B"
end
