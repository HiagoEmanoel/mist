status is-interactive; or exit 2

set -l root (path resolve (status dirname)/..)
cd /; or exit 2
source "$root/mist-async.fish"; or exit 2
source "$root/mist-decors.fish"; or exit 2
source "$root/mist-widgets.fish"; or exit 2

function assert_equal --argument-names expected actual
    if test "$expected" != "$actual"
        printf 'Expected <%s>, got <%s>\n' "$expected" "$actual" >&2
        exit 1
    end
end

assert_equal 'false false 0 0' (string join ' ' (__mist_git_process_data '# branch.head main'))
assert_equal 'false true 0 0' (string join ' ' (__mist_git_process_data '1 M. N... staged'))
assert_equal 'true false 0 0' (string join ' ' (__mist_git_process_data '1 .M N... unstaged' '? new'))
assert_equal 'true true 12 23' (string join ' ' (__mist_git_process_data '# branch.ab +12 -23' '2 MM N... renamed'))

set -g __mist_git_ref branch main abc1234
set -g __mist_git_status false true 12 23
assert_equal '12/23/*/*' (mist_git '%a/%b/%C/%S')
assert_equal x (mist_git -b x %R)
assert_equal y (mist_git -b y %R)

set -g __mist_git_status false false 0 0
set -l blocks (mist_git -n 'literal' '%%r' 'changes: %C' '%r')
assert_equal 'literal|%r||main' (string join '|' -- $blocks)
assert_equal 'literal|%r||main' (string join '|' -- (mist_git -n 'literal' '%%r' 'changes: %C' '%r'))

set -g __mist_git_ref branch 'topic$01%t' abc1234
assert_equal 'topic$01%t' (mist_git '%r')
assert_equal '%topic$01%t/branch' (mist_git '%%%r/%t')

set -g USER mist-test
assert_equal "A mist-test|$hostname" (string join '|' -- (mist_login -n 'A %u' %h))
assert_equal "A|mist-test $hostname" (string join '|' -- (mist_login -n A '%u %h'))
assert_equal 'A /|end' (string join '|' -- (mist_pwd -n 'A %d' end))
assert_equal 'A|/ end' (string join '|' -- (mist_pwd -n A '%d end'))

set -g __mist_info_data 127 230
assert_equal 'status 127|time 230ms' (string join '|' -- (mist_info -n 'status %c' 'time %t'))
assert_equal '[127]' (mist_info -f '[%c]' '%s')

function path
    switch "$argv"
        case 'mtime /proc'
            printf '86340\n'
        case 'mtime -R /proc'
            printf '60\n'
        case '*'
            builtin path $argv
    end
end

set -g __mist_clock_data 86400 0 02 Fri Jan 70 1970
set -g __mist_clock_tz "$TZ"
set -g __mist_clock_request 1440 "$TZ" 1
assert_equal '02 00:00:00 12 AM' (mist_date '%d %H:%m:%s %h %I')
functions -e path

for widget in mist_login mist_git mist_pwd mist_info mist_date mist_line
    $widget --help | string match -qr "Usage: .*$widget"; or exit 1
end

printf 'Mist regression checks passed\n'
