# Bash Common Pitfalls

Oct 4, 2026 · @Den

Each pitfall: BAD, what happens, GOOD. Outputs captured on GNU Bash 5.2.21.

## 1. Quoting & word splitting

Rule: quote every expansion — `"$var"`, `"$(cmd)"`, `"${arr[@]}"`.

```bash
# BAD: unquoted var splits on spaces
f="my file.txt"
ls $f
# ls: cannot access 'my': No such file or directory
# ls: cannot access 'file.txt': No such file or directory
# GOOD
ls "$f"
```

```bash
# BAD: unquoted var also globs
msg="files: *"
echo $msg       # files: my file.txt
# GOOD
echo "$msg"     # files: *
```

```bash
show() { printf '<%s>' "$@"; echo; }
# BAD
wrap() { show $@; };   wrap "a b" c    # <a><b><c>
wrap() { show "$*"; }; wrap "a b" c    # <a b c>
# GOOD
wrap() { show "$@"; }; wrap "a b" c    # <a b><c>
```

```bash
# BAD: empty var breaks [ ]
v=""; [ $v = "x" ]
# [: =: unary operator expected   (rc=2)
# GOOD
[ "$v" = "x" ]; [[ $v == x ]]
```

```bash
# BAD: quotes inside a string are not re-parsed
opts='--name "a b"'
show $opts                    # <--name><"a><b">
# GOOD: build args in an array
opts=(--name "a b")
show "${opts[@]}"             # <--name><a b>
```

```bash
# BAD: single quotes block expansion
echo 'Hi $name'               # Hi $name
# GOOD
echo "Hi $name"               # Hi Bob
```

```bash
# BAD: brace expansion runs before variables
n=3; echo {1..$n}             # {1..3}
# GOOD
for ((i=1; i<=n; i++)); do echo "$i"; done
seq 1 "$n"
```

## 2. Globbing & filenames

Filenames can contain spaces, newlines, leading dashes.

```bash
# BAD: parsing ls
for f in $(ls *.txt); do echo "[$f]"; done
# [a]
# [b.txt]
# [c.txt]
# GOOD: glob directly
for f in ./*.txt; do echo "[$f]"; done
# [./a b.txt]
# [./c.txt]
```

```bash
# BAD: file named '-n.txt' becomes an option
cat *
# cat: invalid option -- '.'
# GOOD
cat -- *
cat ./*
```

```bash
# BAD: no match -> loop runs once with the literal pattern
for f in *.nope; do echo "ran with [$f]"; done
# ran with [*.nope]
# GOOD
shopt -s nullglob          # no match -> empty
files=(*.nope); echo "${#files[@]}"     # 0
shopt -s failglob          # or: no match -> error
# bash: no match: *.nope
# or guard
for f in *.nope; do [[ -e $f ]] || continue; ...; done
```

```bash
# BAD: newline in a filename breaks line-based tools
touch $'new\nline.txt'
find . -name '*.txt' | wc -l                 # 5 (real: 4)
find . -name '*.txt' | xargs ls              # 'cannot access' errors
# GOOD: NUL-delimited
find . -name '*.txt' -print0 | xargs -0 ls
while IFS= read -r -d '' f; do ...; done < <(find . -name '*.txt' -print0)
find . -name '*.txt' -exec ls {} +
```

```bash
# GOTCHA: * skips dotfiles
echo *.txt                 # no .hidden.txt
shopt -s dotglob           # include them

# GOTCHA: ~ does not expand inside quotes
d="~/x"; echo "$d"         # ~/x
d=~/x;   echo "$d"         # /root/x
d="$HOME/x"                # clearest
```

```bash
# Rename by extension (safe)
for f in ./*.jpeg; do mv -- "$f" "${f%.jpeg}.jpg"; done
```

## 3. Tests & comparisons

Strings: `[[ == ]]`. Numbers: `(( ))` or `-eq -lt -gt`.

```bash
# BAD: < > inside [[ ]] compare as strings
[[ 10 > 9 ]]      # FALSE ("1" sorts before "9")
[[ 01 == 1 ]]     # FALSE
# GOOD
(( 10 > 9 ))      # true
[[ 10 -gt 9 ]]    # true
[[ 01 -eq 1 ]]    # true
```

```bash
# BAD: > inside [ ] is a redirection
[ 10 > 9 ]        # rc=0, and creates a file named '9'
# GOOD
[ 10 -gt 9 ]
```

```bash
# BAD: quoted regex = literal string
[[ abc123 =~ "^[a-z]+[0-9]+$" ]]     # no match
# GOOD: unquoted, or store in a variable
[[ abc123 =~ ^[a-z]+[0-9]+$ ]]       # match
re='^[a-z]+[0-9]+$'; [[ $s =~ $re ]] # match (preferred)
```

```bash
# BAD: quoted RHS disables glob
[[ hello == "h*" ]]   # no match
# GOOD
[[ hello == h* ]]     # match
```

```bash
# BAD: unquoted empty var in [ -n ]
v=""; [ -n $v ] && echo "non-empty!"   # prints! (becomes [ -n ])
# GOOD
[ -n "$v" ]; [[ -n $v ]]
```

```bash
# BAD: set -u + unset var in test
set -u; [[ -z $UNSET ]]
# UNSET: unbound variable
# GOOD
[[ -z ${UNSET:-} ]]
[[ -v UNSET ]]          # is it set at all?
```

```bash
# BAD: missing spaces
[[$x == 1]]       # [[: command not found
[ $x==2 ]         # TRUE: one non-empty word
x = 5             # x: command not found
# GOOD
[[ $x == 1 ]]; [ "$x" = 2 ]; x=5
```

```bash
# BAD: = in (( )) assigns
x=5; (( x = 3 )) && echo "$x"    # 3
# GOOD
(( x == 3 ))
```

```bash
# BAD: floats in integer tests
[[ 1.5 -gt 1 ]]
# syntax error: invalid arithmetic operator (error token is ".5")
# GOOD
awk 'BEGIN{exit !(1.5 > 1)}' && echo bigger
(( $(echo "1.5 > 1" | bc) ))
```

```bash
# BAD: count then compare
if [ "$(grep -c root /etc/passwd)" -gt 0 ]; then ...
# GOOD: use exit status
if grep -q root /etc/passwd; then ...
```

## 4. Subshells & scope

Pipes, `( )`, and `$( )` run in subshells. Changes there vanish.

```bash
# BAD: pipe into while -> loop is a subshell
total=0
printf '1\n2\n3\n' | while read -r n; do (( total += n )); done
echo "$total"     # 0
# GOOD
while read -r n; do (( total += n )); done < <(printf '1\n2\n3\n')
echo "$total"     # 6
# or: shopt -s lastpipe  (scripts, job control off)
```

```bash
# BAD
echo hi | read -r x; echo "[$x]"    # []
# GOOD
read -r x <<< hi;    echo "[$x]"    # [hi]
```

```bash
# BAD: counter in command substitution
c=0; inc() { (( c++ )); echo "$c"; }
r=$(inc); echo "r=$r c=$c"           # r=1 c=0
# GOOD: call directly, or return via nameref
inc; echo "$c"
```

```bash
# ( ) vs { }
y=1; (y=2); echo "$y"      # 1  (subshell)
{ y=3; };   echo "$y"      # 3  (same shell)
(cd /tmp); pwd             # unchanged — useful on purpose
```

```bash
# BAD: function vars are global by default
f() { tmp=leaked; for i in 1 2; do :; done; }
i=99; f; echo "$tmp $i"   # leaked 2
# GOOD
f() { local tmp i; tmp=ok; for i in 1 2; do :; done; }
```

```bash
# BAD: local hides the exit code
k() { local out=$(false); echo "rc=$?"; }    # rc=0
# GOOD
k() { local out; out=$(false); echo "rc=$?"; }  # rc=1
```

```bash
# GOTCHA: dynamic scope — callee sees caller's locals
s=global
outer() { local s=outer; inner; }
inner() { echo "$s"; }
outer                       # outer
```

```bash
# BAD: child process can't change parent
bash -c 'export P=1'; echo "[$P]"      # []
bash set_vars.sh; echo "$Z"            # empty
# GOOD: source it
source ./set_vars.sh                   # or: . ./set_vars.sh

# BAD: unexported var invisible to children
v=1; bash -c 'echo "[$v]"'            # []
# GOOD
export v; bash -c 'echo "[$v]"'       # [1]
v=1 bash -c 'echo "[$v]"'             # one-off
```

## 5. set -e surprises

`set -e` is not a safety net. Check critical commands explicitly.

```bash
# GOTCHA: -e is OFF inside anything tested by if / && / || / !
set -e
f() { false; echo "after false"; }
if f; then echo "if-branch"; fi
# after false
# if-branch
f || echo fallback       # prints 'after false', no fallback
# GOOD: explicit checks inside the function
f() { false || return 1; echo "after false"; }
```

```bash
# BAD: (( )) returns 1 when the result is 0
set -e; i=0
(( i++ ))                # script exits, rc=1
# GOOD
(( ++i ))
i=$(( i + 1 ))
(( i++ )) || true
```

```bash
# BAD: pipeline status = last command only
set -e
false | true; echo "continues"
# GOOD
set -o pipefail          # now rc=1, exits
```

```bash
# BAD: failure inside an argument is ignored
set -e
echo "x=$(false)"; echo "continues"    # x=  continues
# GOOD: assign first
x=$(false)               # exits rc=1
echo "x=$x"
```

```bash
# BAD: commands after a failure inside $( ) still run
set -e
x=$(false; echo "ran anyway")
# GOOD (Bash 4.4+)
shopt -s inherit_errexit
```

```bash
# BAD: function whose last line is a false && test
set -e
f() { [[ -n "" ]] && echo yes; }
f; echo "never"          # f returns 1 -> exit
# GOOD
f() { if [[ -n "" ]]; then echo yes; fi; }
```

```bash
# BAD: grep with no match exits 1
set -eo pipefail
n=$(grep -c zzz /etc/passwd)          # exits rc=1
# GOOD
n=$(grep -c zzz /etc/passwd || true)  # n=0
```

## 6. Arithmetic

64-bit signed integers only.

```bash
# BAD: leading zero = octal
m=08;  echo $(( m + 1 ))
# 08: value too great for base (error token is "08")
m=010; echo $(( m ))        # 8
# GOOD: force base 10
echo $(( 10#$m + 1 ))       # 9
month=$(date +%m); (( 10#$month > 6 ))
```

```bash
# BAD: divide before multiply
done=1 total=3
echo $(( done / total * 100 ))   # 0
# GOOD
echo $(( done * 100 / total ))   # 33
```

```bash
# GOTCHA: truncates toward zero
echo $(( 7 / 2 )) $(( -7 / 2 ))  # 3 -3
```

```bash
# BAD: floats
echo $(( 3 * 1.5 ))
# syntax error: invalid arithmetic operator (error token is ".5 ")
# GOOD
echo "scale=2; 3 * 1.5" | bc     # 4.5
awk 'BEGIN{print 3 * 1.5}'       # 4.5
# GOTCHA: bc default scale=0
echo "10/3" | bc                 # 3
```

```bash
# GOTCHA: unset / non-numeric = 0, or a variable name
unset q; echo $(( q + 1 ))       # 1  (silent)
s=abc;   echo $(( s + 1 ))       # 1
abc=5;   echo $(( s + 1 ))       # 6  (s -> abc -> 5)
# GOOD: validate input
[[ $n =~ ^-?[0-9]+$ ]] || die "not an integer: $n"
```

```bash
# BAD: CR from Windows files
n=$'5\r'; (( n > 3 ))
# syntax error: invalid arithmetic operator
# GOOD
n=${n%$'\r'}
```

```bash
# BAD: untrusted input in (( )) or [[ -gt ]] runs commands
x='a[$(touch pwned)]'
(( x > 0 ))          # creates file 'pwned'
[[ $x -gt 0 ]]       # same
# GOOD: validate first
[[ $x =~ ^-?[0-9]+$ ]] || exit 1
```

```bash
# GOTCHA: silent overflow
echo $(( 2**63 ))    # -9223372036854775808

# GOTCHA: printf rounds half to even
printf '%.0f %.0f %.0f\n' 0.5 1.5 2.5   # 0 2 2
```

## 7. Arrays

```bash
# BAD: $arr = first element only
a=(x y z)
echo "$a"         # x
echo "${#a}"      # 1  (length of "x")
# GOOD
echo "${a[@]}"    # x y z
echo "${#a[@]}"   # 3
```

```bash
# BAD: unquoted or [*]
b=("a b" c)
for e in ${b[@]};   do printf '<%s>' "$e"; done   # <a><b><c>
for e in "${b[*]}"; do printf '<%s>' "$e"; done   # <a b c>
# GOOD
for e in "${b[@]}"; do printf '<%s>' "$e"; done   # <a b><c>
```

```bash
# BAD: index loop after unset
c=(a b c d); unset 'c[1]'
echo "${#c[@]} ${!c[*]}"          # 3 0 2 3
for ((i=0; i<${#c[@]}; i++)); do echo "${c[i]}"; done   # a, (empty), c — 'd' missed
# GOOD
for i in "${!c[@]}"; do echo "$i=${c[i]}"; done
c=("${c[@]}")                     # or reindex
```

```bash
# BAD: unquoted unset is a glob
touch d1; d=(a b)
unset d[1]        # matches file 'd1' -> nothing removed
# GOOD
unset 'd[1]'
```

```bash
# BAD: associative array without declare -A
m=(); m[foo]=1; m[bar]=2
declare -p m      # declare -a m=([0]="2")  (keys became 0)
# GOOD
declare -A m; m[foo]=1; m[bar]=2
```

```bash
# GOTCHA: declare inside a function = local
f() { declare -A x=([k]=v); }; f; echo "[${x[k]}]"   # []
f() { declare -gA x=([k]=v); }                         # global
```

```bash
# BAD: += on array without parens appends to element 0
s=(a); s+=b; declare -p s     # ([0]="ab")
# GOOD
s+=(b)
```

```bash
# BAD: passing arrays
show() { echo "$#: $*"; }
arr=(1 "2 3" 4)
show "$arr"                   # 1: 1
# GOOD: expand, or pass the name (nameref)
show "${arr[@]}"              # 3: 1 2 3 4
two() { local -n _a=$1 _b=$2; echo "${#_a[@]} ${#_b[@]}"; }
p=(1 2); q=(3 4 5); two p q   # 2 3
```

```bash
# BAD: capture command output into array
bad=($(printf '%s\n' one "two words"))   # 3 elements, globbed
# GOOD
mapfile -t good < <(printf '%s\n' one "two words")   # 2 elements
```

```bash
# BAD: copying assoc array
declare -A src=([a]=1 [b]=2)
dst=("${src[@]}")             # indexed array, keys lost
# GOOD
declare -A dst
for k in "${!src[@]}"; do dst[$k]=${src[$k]}; done
```

```bash
# Membership test (exact match)
in_arr() { local n=$1 e; shift; for e; do [[ $e == "$n" ]] && return 0; done; return 1; }
in_arr banana "${arr[@]}" && echo found
```

## 8. Redirection & I/O

Redirections apply left to right.

```bash
# BAD: 2>&1 before the file redirect
cmd 2>&1 > out.txt        # stderr -> terminal, out.txt gets stdout only
# GOOD
cmd > out.txt 2>&1
cmd &> out.txt
```

```bash
# BAD: overwrite the file you're reading
sort data.txt > data.txt  # data.txt is now EMPTY (truncated before sort reads)
# GOOD
sort data.txt -o data.txt
tmp=$(mktemp) && sort data.txt > "$tmp" && mv "$tmp" data.txt
sed -i 's/a/b/' data.txt
```

```bash
# BAD: read without -r eats backslashes
read line < p.txt; echo "$line"            # C:tempnew
# BAD: default IFS trims leading/trailing space
read -r l < s.txt; echo "[$l]"             # [lead space]
# GOOD
IFS= read -r line < p.txt                  # C:\temp\new
IFS= read -r l < s.txt;  echo "[$l]"       # [   lead space]
```

```bash
# BAD: last line without trailing newline is skipped
printf 'a\nb' > nl.txt
while read -r l; do ((c++)); done < nl.txt     # c=1
# GOOD
while IFS= read -r l || [[ -n $l ]]; do ((c++)); done < nl.txt   # c=2
```

```bash
# BAD: command inside loop eats the loop's stdin
while read -r h; do ssh "$h" uptime; done < hosts.txt   # only first host runs
# GOOD
while read -r h; do ssh -n "$h" uptime; done < hosts.txt
while read -r h; do cmd < /dev/null; done < hosts.txt
while read -r h <&3; do cmd; done 3< hosts.txt            # separate fd
```

```bash
# BAD: echo with data that looks like options / escapes
v="-n"; echo "$v"         # prints nothing
echo "a\tb"               # a\tb  (no escape in bash)
# GOOD
printf '%s\n' "$v"        # -n
printf 'a\tb\n'           # a<TAB>b
```

```bash
# BAD: sudo doesn't apply to the redirect
sudo echo x > /etc/f      # Permission denied (shell opens the file)
# GOOD
echo x | sudo tee /etc/f > /dev/null
echo x | sudo tee -a /etc/f > /dev/null    # append
```

```bash
# BAD: empty var as redirect target
echo hi > $out            # $out: ambiguous redirect
# GOOD
echo hi > "${out:?out not set}"
```

```bash
# Protect existing files
set -o noclobber
echo x > data.txt         # cannot overwrite existing file
echo x >| data.txt        # explicit override
```

```bash
# GOTCHA: <<- strips TABS only, not spaces
cat <<-EOF
	tab-indented: stripped
    space-indented: kept
	EOF
```

## 9. Commands & exit codes

```bash
# BAD: $? is replaced by every command
false
echo "x"
echo "$?"          # 0 (echo's status)
# GOOD: save it immediately
false; rc=$?
if ! cmd; then echo "failed"; fi
```

```bash
# BAD: cd without a check
cd /nope; rm -rf ./*      # cd fails -> deletes in the CURRENT dir
# GOOD
cd /nope || exit 1
( cd /dir && do_work )
```

```bash
# GOTCHA: $( ) strips ALL trailing newlines
x=$(printf 'a\n\n\n'); printf '[%s]\n' "$x"    # [a]
# GOOD (when they matter)
x=$(printf 'a\n\n\n'; echo .); x=${x%.}
```

```bash
# BAD: exit inside a pipeline exits a subshell only
echo x | { read -r _; exit 3; }
echo "still running"
# GOOD
read -r _ < <(echo x) || exit 3
```

```bash
# GOTCHA: exit codes are 0-255 (mod 256)
exit 256          # -> 0  (success!)
exit -1           # -> 255
return 300        # -> 44
# GOOD: use 0-125; 126+ are reserved meanings
```

```bash
# BAD: aliases don't expand in scripts
alias hi='echo hi'; hi        # hi: command not found
# GOOD: use a function
hi() { echo hi; }
```

```bash
# BAD: which (external, inconsistent)
which ls
# GOOD
command -v jq >/dev/null || { echo "install jq" >&2; exit 1; }
type -t cd        # builtin | file | alias | function | keyword
```

```bash
# BAD: unquoted find pattern — shell globs it first
find . -name *.log | wc -l     # 1  (expanded to x.log)
# GOOD
find . -name '*.log' | wc -l   # 2
```

```bash
# BAD: regex metachars in a literal search
printf 'a.b\naxb\n' | grep -c 'a.b'     # 2
# GOOD
printf 'a.b\naxb\n' | grep -cF 'a.b'    # 1
grep -- "$pattern" file                  # pattern may start with '-'
```

```bash
# BAD: backticks (hard to nest/quote)
x=`echo \`date\``
# GOOD
x=$(echo "$(date)")
```

## 10. Portability

### sh is not bash

On Debian/Ubuntu `/bin/sh` → `dash`.

```bash
# BAD: bash script run with sh
sh script.sh
# [[: not found
# Syntax error: "(" unexpected
sh -c 'echo {1..3}'          # {1..3}
sh -c 'echo $((2**3))'       # expecting primary: "2**3"
sh -c 'echo "a\tb"'          # a<TAB>b  (dash echo interprets escapes)
# GOOD
#!/usr/bin/env bash          # shebang
bash script.sh               # or ./script.sh
```

### Windows line endings (CRLF)

```bash
./crlf.sh
# cannot execute: required file not found   (shebang is '/bin/bash\r')
printf 'x=5\r\n' > v.sh; source v.sh
[[ $x == 5 ]] || echo "x != 5"   # x is '5\r'
# GOOD
sed -i 's/\r$//' crlf.sh        # or: dos2unix crlf.sh
file crlf.sh                    # shows 'with CRLF line terminators'
```

### macOS / BSD tools

Not tested here (Linux box); from standard macOS behavior.

```bash
# macOS ships bash 3.2 (no declare -A, mapfile, ${v^^}, globstar, wait -n)
/bin/bash --version
brew install bash               # then: #!/usr/bin/env bash

# sed -i
sed -i 's/a/b/' f               # GNU
sed -i '' 's/a/b/' f            # BSD
sed -i.bak 's/a/b/' f && rm f.bak   # both (tested on GNU)

# date
date -d '2026-01-01 +1 day' +%F # GNU -> 2026-01-02
date -v+1d +%F                  # BSD
date -d @0 -u +%F               # GNU epoch -> date
date -r 0 -u +%F                # BSD

# stat (file size)
stat -c %s f                    # GNU
stat -f %z f                    # BSD

# grep -P (PCRE): GNU only
grep -oE '[0-9]' f              # portable

# Version guard
(( BASH_VERSINFO[0] >= 5 )) || { echo "need bash 5" >&2; exit 1; }
```

### awk flavors

```bash
awk --version     # mawk / gawk / BSD awk differ
# gawk extensions: gensub(), arrays of arrays, -i inplace
# strftime(): gawk + mawk 1.3.4 (tested), not POSIX awk
```

## 11. Security

Demonstrated with `echo` in place of destructive commands.

```bash
# BAD: empty/unset var turns into /
dir=""
rm -rf $dir/*                    # = rm -rf /*
# GOOD
rm -rf -- "${dir:?dir is empty}"/*
# dir: dir is empty   (aborts)
```

```bash
# BAD: file named '-rf' becomes an option
touch -- -rf; mkdir fake_root
rm *                             # = rm -rf fake_root normal ...
# GOOD
rm -- *
rm ./*
```

```bash
# BAD: eval on input
input='x; echo INJECTED'
eval "echo $input"
# x
# INJECTED
# GOOD: avoid eval; if unavoidable, %q-quote
printf -v safe '%q' "$input"; eval "echo $safe"   # x; echo INJECTED
```

```bash
# BAD: interpolate into bash -c / ssh / sh -c strings
f='a.txt; echo INJECTED2'
bash -c "echo processing $f"
# processing a.txt
# INJECTED2
# GOOD: pass as a positional argument
bash -c 'echo processing "$1"' _ "$f"
ssh host "cat -- $(printf '%q' "$f")"
```

```bash
# BAD: untrusted value in arithmetic (see section 6)
(( user_input > 0 ))             # can run $(...) via a[...] subscript
# GOOD
[[ $user_input =~ ^[0-9]+$ ]] || exit 1
```

```bash
# BAD: predictable temp files (symlink attacks, collisions)
tmp=/tmp/myscript.$$
# GOOD: unique, mode 600/700
tmp=$(mktemp)          # -rw-------
tmpd=$(mktemp -d)      # drwx------
trap 'rm -rf -- "$tmp" "$tmpd"' EXIT

# Private files
( umask 077; echo "$token" > secret )   # -rw-------
```

```bash
# BAD: secrets on the command line (visible in ps, /proc, history)
mytool --password=hunter2
ps -eo args | grep hunter2        # visible to all users
# GOOD: stdin, file, or env (env still visible to same user)
read -rsp "Password: " pw; echo
mytool --password-file <(printf '%s' "$pw")
printf '%s' "$pw" | mytool --password-stdin
```

```bash
# BAD: set -x prints secrets
set -x; auth="admin:$pw"
# + auth='admin:hunter2'
# GOOD: disable around secrets
{ set +x; } 2>/dev/null; auth="admin:$pw"; set -x
```

```bash
# BAD: sourcing untrusted config = running its code
source ./user.conf
# GOOD: parse key=value
declare -A cfg
while IFS='=' read -r k v; do
  [[ $k =~ ^[A-Z_]+$ ]] || continue
  cfg[$k]=$v
done < user.conf
```

```bash
# Hardening checklist
set -Eeuo pipefail
PATH=/usr/local/bin:/usr/bin:/bin   # fixed PATH for cron/sudo scripts
umask 077
shellcheck script.sh
```
