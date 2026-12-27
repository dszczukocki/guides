# Git Daily Hands-On Guide

2026-12-12

Tested on Git 2.56.1 (macOS, Bash 5.3). All demo output comes from real runs of `lab.sh`, except where a section says "Not tested".

This guide is for developers who know `init`, `add`, `commit` and `push`. It does not teach those. Sections are in order of daily usefulness, not difficulty. Each section has a lab you build with one command, so you can run every demo yourself.

## How to use the lab

```bash
mkdir ~/git-practice && cd ~/git-practice
cp /path/to/lab.sh . && chmod +x lab.sh   # lab.sh needs Bash 5
./lab.sh list                             # scenarios, with the guide section for each
./lab.sh amend                            # build one scenario from zero (run again to reset)
cd git-lab/amend/work                     # your clone; origin.git is the remote
(cd ../../.. && ./lab.sh teammate sync)   # a teammate pushes a new commit to main
./lab.sh clean                            # delete the whole git-lab directory
```

- Each scenario folder has `origin.git` (bare remote), `work/` (your clone) and sometimes `teammate/`.
- The lab root is `./git-lab`. Set `GIT_LAB_DIR=/some/path` to change it.
- The script sets `user.name` and `user.email` inside the lab repositories only. It never changes your global config.
- Setup commits have fixed dates. Their hashes match this guide. Hashes of commits that you create differ from the hashes shown here.

### Output conventions

- Lines that start with `$ ` are commands. Other lines are output.
- Output is shown without color. Long paths are shortened to `/path/to/git-lab/...`.
- Demos assume the settings from section 0 (histogram diff, zdiff3 conflicts, `branch.sort`, the aliases `st` and `lg`). `git lg` means `log --oneline --graph --decorate`.
- `WARNING:` marks a command that can destroy work. It comes before the command.
- Section 0 changes your global config. To try it safely, run `export GIT_CONFIG_GLOBAL=$PWD/git-lab/try.gitconfig` first.

### Glossary

| Term | Meaning |
|---|---|
| repository | The `.git` data plus a working tree. |
| working tree | The files you see and edit on disk. |
| staging area | The snapshot that the next commit will contain. (Also called the "index".) |
| commit | A saved snapshot with a message, an author and a parent. |
| HEAD | The commit (usually through a branch) that your working tree is based on. |
| branch | A movable name that points to a commit. |
| remote | Another copy of the repository, usually named `origin`. |
| remote-tracking branch | Your read-only copy of a branch on a remote, for example `origin/main`. `git fetch` updates it. |
| upstream | The remote-tracking branch that a local branch pulls from and pushes to. |
| hunk | One block of changes in a diff. |

---

## 0. Setup in 5 minutes

**Why** Good defaults remove many daily errors and warnings. Set them once.

**When** You use a new computer, or Git prints a hint that you do not understand.

**Lab** `./lab.sh config`, then `cd git-lab/config/work`.

**Demo**

```bash
git config --global user.name "Ada Example"          # name in every commit
git config --global user.email "ada@example.com"
git config --global init.defaultBranch main          # new repositories start with "main"
git config --global fetch.prune true                 # fetch removes remote-tracking branches that the remote deleted
git config --global push.autoSetupRemote true        # first "git push" of a new branch sets the upstream
git config --global diff.algorithm histogram         # clearer diffs when code moves
git config --global merge.conflictStyle zdiff3       # conflict markers also show the original text
git config --global rerere.enabled true              # Git remembers how you resolved a conflict (section 14)
git config --global rebase.autoStash true            # rebase works with uncommitted changes
git config --global rebase.autoSquash true           # "rebase -i" moves fixup! commits for you (section 10)
git config --global rebase.updateRefs true           # rebase also moves other branches inside the rebased range
git config --global branch.sort -committerdate       # "git branch" lists the newest branch first
git config --global help.autocorrect prompt          # typo "git stauts": Git asks "Run status?" in a terminal
git config --global core.editor "nano"               # your editor for commit messages
git config --global alias.st "status -sb"
git config --global alias.lg "log --oneline --graph --decorate"
```

```
$ git config --global --list          # at the end of this section
user.name=Ada Example
user.email=ada@example.com
init.defaultbranch=main
fetch.prune=true
push.autosetupremote=true
diff.algorithm=histogram
merge.conflictstyle=zdiff3
rerere.enabled=true
rebase.autostash=true
rebase.autosquash=true
rebase.updaterefs=true
branch.sort=-committerdate
help.autocorrect=prompt
core.editor=nano
core.excludesfile=/path/to/global_ignore
pull.ff=only
alias.st=status -sb
alias.lg=log --oneline --graph --decorate

$ git st
## main...origin/main
?? secrets.local

$ git lg -3
* 78a7c8d (HEAD -> main, origin/main, origin/HEAD) Add .gitignore and log files
* 48a1e2d Add test.sh
* acc5c2c Add mul command
```

### Choose how `git pull` joins diverged branches

When your branch and its upstream both have new commits, `git pull` must join them. Without a setting, Git stops and asks you to choose. Section 4 shows the error. Choose one. Both are valid.

| Setting | Effect | Choose it when |
|---|---|---|
| `git config --global pull.ff only` | Pull works only when no join is needed. Otherwise it stops. | You want to decide each time, with `git pull --rebase` or `git merge`. |
| `git config --global pull.rebase true` | Pull replays your local commits on top of the upstream. History stays linear. | Your team prefers linear history. |
| `git config --global pull.rebase false` | Pull creates a merge commit. | Your team keeps the true history, or you share local commits with others. |

You can override any setting for one command: `git pull --ff-only`, `--rebase` or `--no-rebase`.

### Ignore files

```
$ git check-ignore -v debug.log
                                    # no output: debug.log is tracked, so check-ignore skips it

$ git check-ignore -v --no-index debug.log keep.log build/output.txt secrets.local README.md
.gitignore:1:*.log	debug.log
.gitignore:2:!keep.log	keep.log
.gitignore:3:build/	build/output.txt

$ git ls-files -ci --exclude-standard      # tracked files that an ignore rule matches
debug.log

$ git rm --cached debug.log                # stop tracking, keep the file on disk
rm 'debug.log'

$ git commit -q -m "Stop tracking debug.log"
$ git status -sb
## main...origin/main [ahead 1]
?? .DS_Store
?? secrets.local
```

`secrets.local` and `.DS_Store` need rules. Put project rules in `.gitignore`. Put personal rules (editor files, `.DS_Store`) in a global ignore file.

```bash
echo "secrets.local" >> .gitignore                     # project rule, shared with the team

# Personal rules. Option A: the default path. Git reads it with no setting.
mkdir -p ~/.config/git && printf '.DS_Store\n*.swp\n' >> ~/.config/git/ignore
# Option B: your own file. This setting replaces the default path of option A.
git config --global core.excludesFile ~/.gitignore_global
```

CAUTION: Use `>>` (append), not `>`. A `>` replaces a global ignore file that you already have.

```
$ git check-ignore -v .DS_Store
/path/to/global_ignore:1:.DS_Store	.DS_Store

$ git status --ignored -sb
## main...origin/main [ahead 1]
 M .gitignore
!! .DS_Store
!! build/
!! debug.log
!! secrets.local
```

**Pitfalls**

- `git check-ignore` prints nothing for tracked files. Add `--no-index`.
- A `.gitignore` rule does not stop tracking of a file that is already tracked. Use `git rm --cached`.
- `rebase.updateRefs` moves every local branch whose tip is inside the rebased range, not only the current branch. Check `git branch -vv` after a large rebase.
- WARNING: `git config --global` edits `~/.gitconfig`. Use `GIT_CONFIG_GLOBAL` to practice.

**Try it**

1. Make the alias `git last` that shows the last commit with its file statistics.
2. Find which rule ignores `build/output.txt`.

<details><summary>Solution</summary>

```
$ git config --global alias.last "log -1 --stat"
$ git last
commit 78a7c8dca34fab6f156c553325b27859a8c09929
Author: Lab User <lab@example.com>
Date:   Mon Mar 2 15:00:00 2026 +0000

    Add .gitignore and log files

 .gitignore | 3 +++
 debug.log  | 1 +
 keep.log   | 1 +
 3 files changed, 5 insertions(+)

$ git check-ignore -v build/output.txt
.gitignore:3:build/	build/output.txt
```

</details>

---

## 1. See what is happening

**Why** Most Git mistakes start with a wrong idea of the current state. Look first.

**When** Before every commit, push, merge or rebase.

**Lab** `./lab.sh inspect`, then `cd git-lab/inspect/work`. The branch `feature/div` has a staged change, an unstaged change and an untracked file.

**Demo**

```
$ git status -sb
## feature/div...origin/feature/div
M  README.md
 M calc.sh
?? scratch.txt
```

The two columns are `staging area` then `working tree`. `M ` is staged. ` M` is not staged. `??` is untracked.

```
$ git diff                    # working tree vs staging area (unstaged changes)
diff --git a/calc.sh b/calc.sh
index 2dc4cf3..8d46eac 100755
--- a/calc.sh
+++ b/calc.sh
@@ -1,5 +1,5 @@
 #!/usr/bin/env bash
-# calc.sh - tiny calculator
+# calc.sh - tiny calculator for integers
 set -euo pipefail
 
 add() {

$ git diff --staged           # staging area vs HEAD (what the next commit contains)
diff --git a/README.md b/README.md
index 9ecfec8..4cc1248 100644
--- a/README.md
+++ b/README.md
@@ -1,3 +1,4 @@
 # Calc Lab
 
 A tiny calculator written in Bash.
+See HELP.md for usage.

$ git diff HEAD --stat        # everything since the last commit
 README.md | 1 +
 calc.sh   | 2 +-
 2 files changed, 2 insertions(+), 1 deletion(-)

$ git diff --word-diff        # mark changed words, not whole lines
 ...
# calc.sh - tiny calculator {+for integers+}
```

### Two dots or three dots

Here `main` has 3 new commits and `feature/div` has 2.

```
$ git log --oneline main..HEAD       # commits on HEAD that main does not have
d3cd9b0 Raise precision to 4 for div
5f67f72 Add div command

$ git log --oneline HEAD..main       # the reverse: what main has that you lack
816d434 Merge feature/help
43dbf7e Add HELP.md
8acfca6 Document test script

$ git diff main..HEAD --stat         # compares the two tips: includes main's new work as "removed"
 HELP.md   | 3 ---
 README.md | 1 -
 app.conf  | 2 +-
 calc.sh   | 7 ++++++-
 4 files changed, 7 insertions(+), 6 deletions(-)

$ git diff main...HEAD --stat        # from the merge base: only YOUR branch's changes
 app.conf | 2 +-
 calc.sh  | 7 ++++++-
 2 files changed, 7 insertions(+), 2 deletions(-)
```

Use `main...HEAD` in `git diff` to see "what this branch adds", as a review does.

### Graph, show and file at a commit

```
$ git log --oneline --graph --all
*   816d434 Merge feature/help
|\  
| * 43dbf7e Add HELP.md
|/  
* 8acfca6 Document test script
| * d3cd9b0 Raise precision to 4 for div
| * 5f67f72 Add div command
|/  
* 48a1e2d Add test.sh
* acc5c2c Add mul command
* 818e6a7 Add app.conf
* 953073a Add calc.sh with add command
* abcbbc4 Add README

$ git show --stat HEAD~1             # one commit: message and files
commit 5f67f721580222b1d5b44edca01e4edd1ddf15be
Author: Lab User <lab@example.com>
Date:   Mon Mar 2 15:00:00 2026 +0000

    Add div command

 calc.sh | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

$ git show main:README.md            # a file as it is on another branch
# Calc Lab

A tiny calculator written in Bash.
Run ./test.sh to check the code.

$ git diff --check                   # find trailing spaces and conflict markers
```

**Pitfalls**

- `git diff` shows nothing for staged changes. Use `git diff --staged`.
- `git diff` ignores untracked files. `git status` lists them.
- `git diff main..HEAD` is not the same as `main...HEAD`. For review, use three dots.

**Try it**

1. List the commits that are on `feature/div` and not on `main`.
2. List the files that `feature/div` changed since it left `main`.

<details><summary>Solution</summary>

```
$ git log --oneline main..HEAD
d3cd9b0 Raise precision to 4 for div
5f67f72 Add div command

$ git diff --name-only main...HEAD
app.conf
calc.sh
```

</details>

---

## 2. Stage and commit with precision

**Why** One commit should hold one idea. Staging parts of a file gives you this.

**When** Your working tree has a feature change, a debug line and an unrelated edit.

**Lab** `./lab.sh staging`, then `cd git-lab/staging/work`. `calc.sh` has a real change and a `DEBUG` line. `app.conf` also changed.

**Demo**

`git add -p` shows one hunk at a time. Keys: `y` stage, `n` skip, `s` split the hunk, `e` edit the hunk by hand, `q` quit, `a` stage this and all later hunks, `d` skip this and all later hunks.

```
$ git add -p calc.sh        # answers: y, s, y, y, n, y
...
(1/2) Stage this hunk [y,n,q,a,d,k,K,j,J,g,/,e,p,P,?]? y     # header comment
(2/2) Stage this hunk [y,n,q,a,d,K,J,g,/,s,e,p,P,?]? s        # this hunk holds 4 changes: split it
Split into 4 hunks.
(2/5) ...+sub() {...                    y    # new function
(3/5) ...usage message                  y
(4/5) ...+echo "DEBUG: args=$*" >&2     n    # keep the debug line out
(5/5) ...+  sub) sub "$2" "$3" ;;       y

$ git status -sb
## main...origin/main
 M app.conf
MM calc.sh

$ git diff                  # what is left: the DEBUG line and app.conf
...
+echo "DEBUG: args=$*" >&2
```

`MM` means calc.sh has both staged and unstaged changes. `git commit -v` shows the staged diff in your editor, so you can review it while you write the message:

```
$ git commit -v             # editor buffer (with GIT_EDITOR=cat)

# Changes to be committed:
#	modified:   calc.sh
#
# Changes not staged for commit:
#	modified:   app.conf
#	modified:   calc.sh
#
# ------------------------ >8 ------------------------
diff --git a/calc.sh b/calc.sh
...

$ git commit -m "Add sub command"
[main 865bd49] Add sub command
 1 file changed, 7 insertions(+), 2 deletions(-)
```

### Unstage and discard

```
$ git add app.conf && git status -sb
## main...origin/main
M  app.conf
 M calc.sh

$ git restore --staged app.conf     # unstage; the working tree keeps the change
$ git status -sb
## main...origin/main
 M app.conf
 M calc.sh
```

WARNING: `git restore <file>` discards unstaged changes. You cannot undo it.

```
$ git restore app.conf              # discard the change in the working tree
$ git restore --source=HEAD~2 --staged --worktree calc.sh   # take the file from an older commit
```

### A good commit message

- Line 1: at most 72 characters, imperative ("Add sub command", not "Added").
- Line 2: empty.
- Body: why you made the change, not what (the diff shows what).

**Pitfalls**

- `git add -p` does not offer new (untracked) files. Run `git add -N <file>` first, or `git add <file>`.
- `git add .` stages everything, including the `DEBUG` line. Run `git diff --staged` before you commit.
- After `git add -p`, later edits to the same file stay unstaged (`MM`).

**Try it**

1. Run `git add .`, then unstage only `app.conf`.
2. Commit the `sub` command and leave `DEBUG` and `app.conf` out.

<details><summary>Solution</summary>

```
$ git add . && git restore --staged app.conf && git status -sb
## main...origin/main
 M app.conf
M  calc.sh
```

For task 2, rebuild the lab, run the `git add -p` answers from the demo, then:

```
$ git commit -q -m "Add sub command" && git show --stat --format=%s HEAD && git status -sb
Add sub command

 calc.sh | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)
## main...origin/main [ahead 1]
 M app.conf
 M calc.sh
```

</details>

---

## 3. Branches

**Why** Branches are cheap. Use one for each task.

**When** You start a task, switch tasks or remove old work.

**Lab** `./lab.sh branches`, then `cd git-lab/branches/work`.

**Demo**

```
$ git branch -vv                       # branches, tips and upstreams
  old-experiment 165bc68 Try mod command
  feature/div    54e6546 [origin/feature/div] Raise precision to 4
  fix/typo       e366b32 Document test script
* main           e366b32 [origin/main] Document test script

$ git branch --merged                  # safe to delete
  fix/typo
* main

$ git branch --no-merged               # still has unique commits
  old-experiment
  feature/div

$ git branch -d fix/typo
Deleted branch fix/typo (was e366b32).

$ git branch -d old-experiment
error: the branch 'old-experiment' is not fully merged
hint: If you are sure you want to delete it, run 'git branch -D old-experiment'
```

WARNING: `git branch -D` deletes a branch that has unmerged commits. Section 9 shows how to recover.

```
$ git branch -D old-experiment
Deleted branch old-experiment (was 165bc68).

$ git switch -c feature/help           # create and switch
Switched to a new branch 'feature/help'

$ git switch -                         # back to the previous branch
Switched to branch 'main'

$ git branch -m feature/help feature/help-page    # rename
```

`git switch` and `git restore` replace the old `git checkout`.

### Switch with local changes

Git carries your changes to the other branch when it can.

```
$ echo "# local edit" >> README.md
$ git switch feature/div               # README.md is the same on both branches: it comes along
Switched to branch 'feature/div'
M	README.md

$ echo "# local edit" >> calc.sh       # now calc.sh differs between branches
$ git switch main
error: Your local changes to the following files would be overwritten by checkout:
	calc.sh
Please commit your changes or stash them before you switch branches.
Aborting
```

Commit the changes or stash them (section 6).

### Detached HEAD

```
$ git switch --detach HEAD~1           # look at an old commit; HEAD points to a commit, not a branch
HEAD is now at 882f28a Add div command
$ git status -sb
## HEAD (no branch)
```

If you commit here and then switch away, Git warns you:

```
$ git switch main
Warning: you are leaving 1 commit behind, not connected to
any of your branches:

  c8f946c experiment on detached HEAD

If you want to keep it by creating a new branch, this may be a good time
to do so with:

 git branch <new-branch-name> c8f946c
```

Run `git branch rescue c8f946c` (or `git switch -c rescue` before you leave).

**Pitfalls**

- With `branch.sort -committerdate`, the list is not alphabetical.
- A branch name with `/` (`feature/div`) is only a name. It does not nest.
- Commits on a detached HEAD are lost after a while unless a branch points to them.

**Try it**

Delete every merged branch except `main`. Keep `old-experiment`.

<details><summary>Solution</summary>

```
$ git branch -d fix/typo; git branch -d old-experiment; git branch --list
Deleted branch fix/typo (was e366b32).
error: the branch 'old-experiment' is not fully merged
hint: If you are sure you want to delete it, run 'git branch -D old-experiment'
  old-experiment
  feature/div
* main
```

`-d` protects the unmerged branch.

</details>

---

## 4. Sync with the remote

**Why** Your clone does not update by itself. A clear fetch-then-decide routine prevents surprise merges.

**When** You start the day, before you push, and after a push is rejected.

**Lab** `./lab.sh sync`, then `cd git-lab/sync/work`. A teammate clone exists in `git-lab/sync/teammate`.

**Demo**

```
$ (cd ../../.. && ./lab.sh teammate sync)       # teammate pushes a commit
Teammate pushed to origin/main:
10f25d2 Add teammate note 1

$ git status -sb                                # Git does not know yet
## main...origin/main

$ git fetch                                     # update remote-tracking branches only
From /path/to/git-lab/sync/origin
   48a1e2d..10f25d2  main       -> origin/main

$ git status -sb
## main...origin/main [behind 1]

$ git log --oneline HEAD..origin/main           # what you would get
10f25d2 Add teammate note 1

$ git diff HEAD...origin/main --stat
 notes/teammate-1.md | 1 +
 1 file changed, 1 insertion(+)

$ git pull --ff-only
Updating 48a1e2d..10f25d2
Fast-forward
 notes/teammate-1.md | 1 +
 create mode 100644 notes/teammate-1.md
```

### When both sides have new commits

Make a local commit, then let the teammate push again. Now `git status -sb` shows `[ahead 1, behind 1]`.

```
$ git pull
hint: You have divergent branches and need to specify how to reconcile them.
hint:   git config pull.rebase false  # merge
hint:   git config pull.rebase true   # rebase
hint:   git config pull.ff only       # fast-forward only
fatal: Need to specify how to reconcile divergent branches.

$ git pull --ff-only
hint: Diverging branches can't be fast-forwarded, you need to either:
hint: 	git merge --no-ff
hint: 	git rebase
fatal: Not possible to fast-forward, aborting.
```

| Command | Result | History | Use when |
|---|---|---|---|
| `git pull --ff-only` | Moves forward or stops | Unchanged | Safe default check. You decide next. |
| `git pull --rebase` | Replays your commits on top | Linear. Your commits get new hashes. | Your local commits are not shared. |
| `git pull --no-rebase` | Creates a merge commit | Shows the real branching | You want to keep the commits as they are. |

```
$ git pull --rebase
Rebasing (1/1)Successfully rebased and updated refs/heads/main.

$ git lg
* 2b37703 (HEAD -> main) Mention sub in README
* 8529f55 (origin/main, origin/HEAD) Add teammate note 2
* 10f25d2 Add teammate note 1
...
```

With `--no-rebase` (reset the lab first):

```
$ git pull --no-rebase --no-edit
Merge made by the 'ort' strategy.
 notes/teammate-1.md | 1 +

$ git lg
*   ddeae7f (HEAD -> main) Merge branch 'main' of /path/to/git-lab/sync/origin
|\  
| * 10f25d2 (origin/main, origin/HEAD) Add teammate note 1
* | 831f54d Mention sub in README
|/  
* 48a1e2d Add test.sh
```

Undo a pull that you do not like with `git reset --hard ORIG_HEAD` (section 9).

### Push a new branch and rewrite it safely

```
$ git switch -c feature/sub
$ git push                                  # push.autoSetupRemote sets the upstream
To /path/to/git-lab/sync/origin.git
 * [new branch]      feature/sub -> feature/sub
branch 'feature/sub' set up to track 'origin/feature/sub'.
```

Without `push.autoSetupRemote`, the first `git push` fails with `fatal: The current branch feature/sub has no upstream branch.` Use `git push -u origin <branch>`.

After you amend or rebase a pushed branch, a normal push fails:

```
$ git push
 ! [rejected]        feature/sub -> feature/sub (non-fast-forward)
```

WARNING: `--force` overwrites the remote branch with no check. Use `--force-with-lease`. It fails if the remote branch is not at the commit that your `origin/<branch>` shows.

`--force-if-includes` adds one more check. A background fetch (for example, from your IDE) can update `origin/<branch>` without your knowledge. Then the lease alone passes, and you overwrite commits that you never saw. With `--force-if-includes`, Git also checks that your branch once contained the remote tip.

```
$ git push --force-with-lease --force-if-includes
To /path/to/git-lab/sync/origin.git
 + 8697335...cf22265 feature/sub -> feature/sub (forced update)
```

Now a teammate pushes to the same branch, and you amend again without a fetch. The same command stops:

```
$ git push --force-with-lease --force-if-includes
 ! [rejected]        feature/sub -> feature/sub (stale info)
error: failed to push some refs to '/path/to/git-lab/sync/origin.git'

$ git fetch
   cf22265..d8730ad  feature/sub -> origin/feature/sub

$ git log --oneline HEAD..origin/feature/sub    # read their work, then rebase on it or talk to them
d8730ad Teammate adds t.txt
cf22265 Add sub notes
```

### Delete and prune

```
$ git push origin --delete feature/old          # delete a branch on the remote
 - [deleted]         feature/old

$ git fetch                                     # the teammate deleted feature/sub: fetch.prune removes your copy
 - [deleted]         (none)     -> origin/feature/sub

$ git branch -vv                                # your local branch now has no upstream
* feature/sub 3e17d41 [origin/feature/sub: gone] Add sub notes
  main        48a1e2d [origin/main] Add test.sh
```

Without `fetch.prune`, use `git fetch --prune` or `git remote prune origin`.

**Pitfalls**

- `git fetch` never changes your working tree. `git pull` = fetch + join.
- WARNING: Do not force-push `main` or a branch that others use.
- `[gone]` means the remote deleted the branch. Delete the local branch if you are done with it.
- The hashes in this section differ from yours, because the teammate commits are made at run time for some steps.

**Try it**

The teammate pushes two commits. Get both with no merge commit.

<details><summary>Solution</summary>

```
$ (cd ../../.. && ./lab.sh teammate sync && ./lab.sh teammate sync)
$ git fetch && git log --oneline HEAD..origin/main
   48a1e2d..8529f55  main       -> origin/main
8529f55 Add teammate note 2
10f25d2 Add teammate note 1

$ git pull --ff-only
Updating 48a1e2d..8529f55
Fast-forward
 notes/teammate-1.md | 1 +
 notes/teammate-2.md | 1 +
 2 files changed, 2 insertions(+)
```

</details>

---

## 5. Fix the last commit

**Why** You see a typo or a missing file right after you commit.

**When** The commit is not yet shared with others.

**Lab** `./lab.sh amend`, then `cd git-lab/amend/work`. The last commit has the message "Add dv comand", the author "Wrong Name", and `README.md` is staged but not committed.

**Demo**

```
$ git status -sb
## main...origin/main [ahead 1]
M  README.md

$ git log --format="%h %an <%ae> %s" -3
18b3116 Wrong Name <wrong@example.com> Add dv comand
2ae8f9b Lab User <lab@example.com> Add sub command
48a1e2d Lab User <lab@example.com> Add test.sh
```

`[ahead 1]` shows the commit is local only. It is safe to change.

WARNING: `--amend` makes a new commit with a new hash. Never amend a commit that you already pushed to a shared branch.

```
$ git commit --amend -m "Add div command"       # new message, and the staged README.md joins the commit
[main 0d1e09f] Add div command
 Author: Wrong Name <wrong@example.com>
 2 files changed, 7 insertions(+), 1 deletion(-)

$ git commit --amend --no-edit                  # add more staged files, keep the message

$ git commit --amend --reset-author --no-edit   # author = your current user.name/user.email
[main bc90500] Add div command
 2 files changed, 7 insertions(+), 1 deletion(-)

$ git log --format="%h %an <%ae> %s" -2
bc90500 Lab User <lab@example.com> Add div command
2ae8f9b Lab User <lab@example.com> Add sub command
```

### Split the last commit

```
$ git reset --soft HEAD~1                       # remove the commit; keep all changes staged
$ git restore --staged calc.sh README.md        # unstage everything
$ git add calc.sh && git commit -m "Add div command"
$ git add README.md && git commit -m "Document div command"
$ git lg -4
* e7edb13 (HEAD -> main) Document div command
* 94c101e Add div command
* 2ae8f9b (origin/main, origin/HEAD) Add sub command
* 48a1e2d Add test.sh
```

### If you already pushed

After you push and then amend, `git status -sb` shows `[ahead 1, behind 1]`, and the push fails:

```
$ git push
 ! [rejected]        main -> main (non-fast-forward)
```

Do not force-push a shared branch. Add a new fix commit, or use `git revert` (section 8). On your own feature branch, use `--force-with-lease` (section 4).

**Pitfalls**

- `--amend` keeps the author date. Only `--reset-author` or `--date` changes it. The committer date always changes.
- `git commit --amend -a` stages all tracked changes. Check `git status` first.
- To undo an amend, see section 9 (`git reset --soft HEAD@{1}`).

**Try it**

Keep `README.md` out of the commit. Fix only the message.

<details><summary>Solution</summary>

```
$ git restore --staged README.md; git commit --amend -m "Add div command"; git status -sb
[main 329bb07] Add div command
 Author: Wrong Name <wrong@example.com>
 1 file changed, 6 insertions(+), 1 deletion(-)
## main...origin/main [ahead 1]
 M README.md
```

</details>

---

## 6. Stash

**Why** A stash saves your uncommitted work and gives you a clean working tree.

**When** You must switch branches, pull or fix something urgent, and the work is not ready to commit.

**Lab** `./lab.sh stash`, then `cd git-lab/stash/work`. Two tracked files changed, and `notes.txt` is untracked.

**Demo**

```
$ git status -sb
## main...origin/main
 M app.conf
 M calc.sh
?? notes.txt

$ git stash push -m "sub command WIP"          # tracked changes only
Saved working directory and index state On main: sub command WIP

$ git stash push -u -m "notes only"            # -u: include untracked files
Saved working directory and index state On main: notes only

$ git stash list
stash@{0}: On main: notes only
stash@{1}: On main: sub command WIP

$ git stash show -p stash@{1}                  # the full diff of a stash
diff --git a/app.conf b/app.conf
...
-log_level=info
+log_level=debug
...

$ git stash pop                                # apply stash@{0} and delete it
$ git stash apply                              # apply and KEEP (here: stash@{0}, the sub command stash)
$ git stash list
stash@{0}: On main: sub command WIP
```

WARNING: `git stash drop` and `git stash clear` delete stashes. Recovery is hard.

```
$ git restore . && git stash drop
Dropped refs/stash@{0} (564c817d5537294210ddc25d30e9f6c90fa82dd5)
```

### Stash part of the work, or use a path

```
$ printf "n\ny\n" | git stash push -p -m "only app.conf"     # answer per hunk
(1/1) Stash this hunk [y,n,q,a,d,e,p,P,?]? 
Saved working directory and index state On main: only app.conf

$ git stash push -m "calc only" calc.sh        # or name the path
```

### Turn a stash into a branch

```
$ git stash branch feature/from-stash          # new branch from the commit where you stashed, then pop
Switched to a new branch 'feature/from-stash'
...
Dropped refs/stash@{0} (f4f1892e6259c2411c9204262bbd4569e59ac6c8)
```

Use this when `git stash pop` conflicts.

### A pop with a conflict

```
$ git stash pop
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
...
The stash entry is kept in case you need it again.
```

Resolve the conflict like in section 7. Then run `git stash drop`.

**Pitfalls**

- `git stash` without `-u` leaves untracked files behind.
- `git stash show` with no argument shows `stash@{0}` only. It does not list untracked files. Add `-u` (`git stash show -u`) to see them.
- A stash belongs to the repository, not to a branch. Name it with `-m`.

**Try it**

Stash only `calc.sh`. Then pop it on a new branch `other`.

<details><summary>Solution</summary>

```
$ git stash push -m "calc only" calc.sh; git status -sb; git stash list
Saved working directory and index state On main: calc only
## main...origin/main
 M app.conf
?? notes.txt
stash@{0}: On main: calc only

$ git switch -c other && git stash pop && git status -sb
Switched to a new branch 'other'
...
## other
 M app.conf
 M calc.sh
?? notes.txt
```

</details>

---

## 7. Update your branch with main

**Why** Your branch falls behind `main`. You must add the new work before you merge.

**When** A pull request shows "branch is out of date", or tests need the newest `main`.

**Lab** `./lab.sh update-branch`, then `cd git-lab/update-branch/work`. `feature/div` has 2 commits. `origin/main` has 2 new commits. One change conflicts.

```
$ git log --oneline --graph --all
* f8cc96a Raise precision to 3
* e31eee9 Document test script
| * cc654ed Raise precision to 4
| * 5f67f72 Add div command
|/  
* 48a1e2d Add test.sh
```

### Merge or rebase

| | Merge `origin/main` into your branch | Rebase your branch onto `origin/main` |
|---|---|---|
| Result | One new merge commit | Your commits are copied after `main`. New hashes. |
| History | Shows the real order | Linear |
| Conflicts | Solve once | Solve per commit (can repeat) |
| Push after | Normal `git push` | `git push --force-with-lease` |
| Use when | The branch is shared. The team keeps true history. | The branch is yours. The team wants linear history. |
| Undo | `git merge --abort`, or `git reset --hard ORIG_HEAD` | `git rebase --abort`, or `git reset --hard ORIG_HEAD` |

### Merge flow

```
$ git merge origin/main
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
Automatic merge failed; fix conflicts and then commit the result.

$ git status -sb
## feature/div...origin/feature/div
M  README.md
UU app.conf

$ cat app.conf
mode=dev
<<<<<<< HEAD
precision=4
||||||| 48a1e2d
precision=2
=======
precision=3
>>>>>>> origin/main
log_level=info
```

With `zdiff3` the markers show three parts:

- Between `<<<<<<<` and `|||||||`: your side (HEAD).
- Between `|||||||` and `=======`: the original text (the common ancestor).
- Between `=======` and `>>>>>>>`: the other side.

```
$ git diff --name-only --diff-filter=U           # list conflicted files
app.conf

$ git log --merge --oneline                      # only the commits that touch the conflict
f8cc96a Raise precision to 3
cc654ed Raise precision to 4
```

Edit the file. Remove all markers. Keep the lines you want. Then stage and commit:

```
$ printf 'mode=dev\nprecision=4\nlog_level=info\n' > app.conf
$ git add app.conf && git commit --no-edit
[feature/div 29f8b56] Merge remote-tracking branch 'origin/main' into feature/div

$ git log --oneline --graph
*   29f8b56 Merge remote-tracking branch 'origin/main' into feature/div
|\  
| * f8cc96a Raise precision to 3
| * e31eee9 Document test script
* | cc654ed Raise precision to 4
* | 5f67f72 Add div command
|/  
* 48a1e2d Add test.sh
```

To quit before you finish: `git merge --abort`.

### Rebase flow (reset the lab first)

```
$ git rebase origin/main
Rebasing (2/2)Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
error: could not apply cc654ed... Raise precision to 4
hint: Resolve all conflicts manually, mark them as resolved with
hint: "git add/rm <conflicted_files>", then run "git rebase --continue".
hint: You can instead skip this commit: run "git rebase --skip".
hint: To abort and get back to the state before "git rebase", run "git rebase --abort".

$ cat app.conf
mode=dev
<<<<<<< HEAD
precision=3
||||||| parent of cc654ed (Raise precision to 4)
precision=2
=======
precision=4
>>>>>>> cc654ed (Raise precision to 4)
log_level=info
```

Look at which side is which. In a rebase, the sides are swapped:

| | `HEAD` / `--ours` | `--theirs` |
|---|---|---|
| merge | Your branch | The branch you merge in |
| rebase | The new base (`origin/main`, plus the commits already replayed) | The commit that Git replays now (your commit) |

The reason: a rebase checks out the new base, then replays your commits one by one onto it. So "ours" is the base.

```
$ git restore --theirs app.conf && cat app.conf     # your commit's version
mode=dev
precision=4
log_level=info

$ git restore --ours app.conf && cat app.conf       # the upstream version
mode=dev
precision=3
log_level=info
```

Finish with the version that you want:

```
$ printf 'mode=dev\nprecision=4\nlog_level=info\n' > app.conf
$ git add app.conf && git rebase --continue
[detached HEAD dc14e44] Raise precision to 4
Successfully rebased and updated refs/heads/feature/div.

$ git log --oneline --graph
* dc14e44 Raise precision to 4
* 8c88b1a Add div command
* f8cc96a Raise precision to 3
* e31eee9 Document test script
* 48a1e2d Add test.sh

$ git push
 ! [rejected]        feature/div -> feature/div (non-fast-forward)

$ git push --force-with-lease --force-if-includes
 + cc654ed...dc14e44 feature/div -> feature/div (forced update)
```

| Rebase command | Effect |
|---|---|
| `git rebase --continue` | Go on, after you ran `git add` |
| `git rebase --skip` | Drop the commit that conflicts |
| `git rebase --abort` | Go back to the state before the rebase |

The first push fails because rebase gave your commits new hashes. That is normal.

**Pitfalls**

- Do not leave `<<<<<<<` in a file. `git diff --check` finds them.
- During a rebase, `git status -sb` shows `## HEAD (no branch)`. This is normal.
- WARNING: do not rebase a branch that other people have based work on.
- `git rebase --skip` removes your commit from the result.

**Try it**

Rebase, and on the conflict keep the upstream value (`precision=3`) using one command. Then push.

<details><summary>Solution</summary>

```
$ git rebase origin/main
$ git restore --ours app.conf && cat app.conf
mode=dev
precision=3
log_level=info

$ git add app.conf && git rebase --continue
Successfully rebased and updated refs/heads/feature/div.

$ git push --force-with-lease --force-if-includes
 + cc654ed...dc53292 feature/div -> feature/div (forced update)
```

In a rebase, `--ours` is the upstream.

</details>

---

## 8. Undo anything

**Why** Git can undo almost every mistake. The right command depends on what is already saved and shared.

**When** You regret a change, a commit, a merge or a push.

### I want to... command

| I want to... | Command |
|---|---|
| Unstage a file | `git restore --staged <file>` |
| Discard changes to a file | `git restore <file>` (WARNING: no undo) |
| Get a file from an older commit | `git restore --source=<commit> -- <file>` |
| Undo the last commit, keep the changes staged | `git reset --soft HEAD~1` |
| Undo the last commit, keep the changes unstaged | `git reset HEAD~1` (same as `--mixed`) |
| Undo the last commit and delete the changes | `git reset --hard HEAD~1` (WARNING) |
| Undo a commit that is already pushed | `git revert <commit>` |
| Undo a merge commit that is pushed | `git revert -m 1 <merge>` |
| Cancel a merge, rebase or cherry-pick | `git merge --abort` / `rebase --abort` / `cherry-pick --abort` |
| Delete untracked files | `git clean -nd`, then `git clean -fd` |
| Go back after a bad reset, rebase or pull | `git reset --hard ORIG_HEAD` or section 9 |

**Lab** `./lab.sh undo`, then `cd git-lab/undo/work`. History is pushed. It has a bad commit ("Add pow command"), a merge commit, and a dirty working tree.

```
$ git lg
* fe3fbe5 (HEAD -> main, origin/main, origin/HEAD) Update docs
*   1a066d4 Merge feature/banner
|\  
| * 1a1c1b5 (feature/banner) Add banner.txt
* | 3740f49 Add pow command
* | fe9d847 Add div command
|/  
* 48a1e2d Add test.sh
```

### Working tree and staging area

```
$ git restore --staged README.md           # unstage
$ git restore calc.sh README.md            # discard (WARNING)
$ git clean -nd                            # dry run: what would go?
Would remove tmp.log

$ git clean -fd                            # WARNING: deletes untracked files for good
Removing tmp.log

$ git status -sb
## main...origin/main
```

`git clean -ndx` also lists ignored files. `-X` lists only ignored files.

### Older versions of a file

```
$ git restore --source=HEAD~3 -- calc.sh && git status -sb && git diff --stat
## main...origin/main
 M calc.sh
 calc.sh | 7 +------
 1 file changed, 1 insertion(+), 6 deletions(-)

$ git restore --source=HEAD -- calc.sh     # put it back
```

### The three modes of `reset`

| Mode | HEAD moves | Staging area | Working tree |
|---|---|---|---|
| `--soft` | yes | kept | kept |
| `--mixed` (default) | yes | reset | kept |
| `--hard` | yes | reset | reset (WARNING) |

```
$ git switch -c play                                  # practice branch
$ echo "a" >> README.md && git commit -q -am "Play 1"
$ echo "b" >> README.md && git commit -q -am "Play 2"
$ git reset --soft HEAD~1 && git status -sb
## play
M  README.md

$ git commit -q -m "Play 2 again" && git reset --mixed HEAD~1 && git status -sb
Unstaged changes after reset:
M	README.md
## play
 M README.md

$ git commit -q -am "Play 2 once more"; git reset --hard HEAD~1 && git status -sb
HEAD is now at ed9c927 Play 1
## play
```

### Revert: undo with a new commit

`revert` is safe for shared history. Files that the revert changes must have no local changes.

```
$ git switch main && git branch -D play
$ git revert --no-edit HEAD~2              # HEAD~2 is "Add pow command"
[main a477fb3] Revert "Add pow command"
 1 file changed, 1 insertion(+), 6 deletions(-)

$ git push
   fe3fbe5..a477fb3  main -> main
```

A merge commit has two parents. Tell Git which side to keep with `-m 1` (parent 1 = the branch you merged into). Reset the lab first, and clean the working tree with `git restore --staged . && git restore . && git clean -fdq`. Then `HEAD~1` is the merge commit:

```
$ git revert --no-edit HEAD~1
error: commit 1a066d4f518bce43ee2766d403216cbfcdd906b2 is a merge but no -m option was given.
fatal: revert failed

$ git revert -m 1 --no-edit HEAD~1
[main f46983c] Revert "Merge feature/banner"
 1 file changed, 1 deletion(-)
 delete mode 100644 banner.txt
```

**Pitfalls**

- `git revert` fails when a file that it must change has local changes: `error: Your local changes to the following files would be overwritten by merge`. Stash first.
- After you revert a merge, a later merge of the same branch does not bring back the reverted changes. Git thinks that they are already merged. Revert the revert first.
- `git reset --hard` on a pushed branch makes a conflict with the remote. Use `revert`.

**Try it**

Revert the "Add pow command" commit while the working tree is dirty. Keep your edits.

<details><summary>Solution</summary>

```
$ git stash push -u -q -m tmp && git revert --no-edit HEAD~2 && git stash pop
[main dd50136] Revert "Add pow command"
 1 file changed, 1 insertion(+), 6 deletions(-)
Auto-merging calc.sh
...
$ git status -sb
## main...origin/main [ahead 1]
 M README.md
 M calc.sh
?? tmp.log
```

</details>

---

## 9. Reflog: get lost work back

**Why** Git records every move of HEAD and of each branch in the reflog. "Lost" commits are normally still there.

**When** After `reset --hard`, a deleted branch, a bad rebase or a bad amend.

**Lab** `./lab.sh reflog`, then `cd git-lab/reflog/work`. The branch `feature/export` has 3 commits.

**Demo**

```
$ git reset --hard HEAD~2          # WARNING: two commits seem to vanish
HEAD is now at c3d83ff Add mod command

$ git reflog -4
c3d83ff HEAD@{0}: reset: moving to HEAD~2
631b675 HEAD@{1}: commit: Document new commands
ab69c5b HEAD@{2}: commit: Add pow command
c3d83ff HEAD@{3}: commit: Add mod command

$ git reset --hard HEAD@{1}        # go back to where HEAD was one move ago
HEAD is now at 631b675 Document new commands
```

`ORIG_HEAD` is the position before the last risky command (reset, merge, rebase, pull).

### A deleted branch

```
$ git switch main
$ git branch -D feature/export
Deleted branch feature/export (was 631b675).

$ git reflog -3
48a1e2d HEAD@{0}: checkout: moving from feature/export to main
631b675 HEAD@{1}: reset: moving to HEAD@{1}
c3d83ff HEAD@{2}: reset: moving to HEAD~2

$ git branch feature/export HEAD@{1}     # or use the hash that "branch -D" printed
$ git lg --all -4
* 631b675 (feature/export) Document new commands
* ab69c5b Add pow command
* c3d83ff Add mod command
* 48a1e2d (HEAD -> main, origin/main, origin/HEAD) Add test.sh
```

### A bad rebase

```
$ GIT_SEQUENCE_EDITOR="sed -i '' -e 's/^pick/drop/'" git rebase -i HEAD~3    # drops all 3 commits
Successfully rebased and updated refs/heads/feature/export.

$ git reflog -4
48a1e2d HEAD@{0}: rebase (finish): returning to refs/heads/feature/export
48a1e2d HEAD@{1}: rebase (start): checkout HEAD~3
631b675 HEAD@{2}: checkout: moving from main to feature/export
48a1e2d HEAD@{3}: checkout: moving from feature/export to main

$ git reset --hard ORIG_HEAD
HEAD is now at 631b675 Document new commands
```

(The `sed` command is a macOS form. On Linux, use `sed -i`.)

**Useful forms**

- `HEAD@{1}`: HEAD one move ago. `main@{1}`: main one move ago.
- `git reflog show <branch>`: moves of one branch.
- `git reflog --date=relative`: show times. `main@{yesterday}` works too.
- `git fsck --lost-found`: list unreachable commits when the reflog has no entry.

**Pitfalls**

- The reflog is local. It is not pushed and a fresh clone has none.
- Entries expire (about 90 days, 30 days for unreachable commits, by default).
- Uncommitted changes that you discard with `restore` or `reset --hard` are not in the reflog.
- Numbers like `HEAD@{2}` change after each move. Read the reflog again before you use a number.

**Try it**

1. Delete `feature/export` with `-D`, then bring it back.
2. Amend a commit, then undo the amend.

<details><summary>Solution</summary>

```
$ git switch -q main; git branch -D feature/export
Deleted branch feature/export (was 631b675).
$ git reflog --format="%h %gs" -3
48a1e2d checkout: moving from feature/export to main
631b675 commit: Document new commands
ab69c5b commit: Add pow command
$ git branch feature/export 631b675

$ git switch -q feature/export; git commit --amend -m "Docs" -q; git reset --soft HEAD@{1}; git log --oneline -1
631b675 Document new commands
```

</details>

---

## 10. Clean history before review

**Why** Reviewers read commits, not your typing history. Make each commit one clear step that passes tests.

**When** Before you open a pull request, if the branch has "wip", "fix typo" or "oops" commits.

**Lab** `./lab.sh cleanup-history`, then `cd git-lab/cleanup-history/work`.

```
$ git log --oneline main..HEAD
a5481c4 Document div and pow commands
6d14378 wip again
17af239 fix typo
d72d4ed Add pow command
04b3eb2 wip
5034c1b Add div command
```

**Demo**

First check which commits fail. `--exec` runs a command after each commit:

```
$ git rebase -i --exec "bash test.sh" main
...
Executing: bash test.sh
FAIL: calc.sh pow 2 3 gave [usage: calc.sh add|mul|div A B], want [8]
warning: execution failed: bash test.sh
You can fix the problem, and then run

  git rebase --continue

$ git rebase --abort
```

The commit "wip" adds a test for `pow` before `pow` exists. Now clean up in one rebase. The todo list (oldest first):

```
pick 5034c1b # Add div command
pick 04b3eb2 # wip
pick d72d4ed # Add pow command
pick 17af239 # fix typo
pick 6d14378 # wip again
pick a5481c4 # Document div and pow commands
```

Edit it to:

```
pick 5034c1b Add div command
fixup 17af239 fix typo            # moved up: merge into the line above, drop its message
pick d72d4ed Add pow command
drop 04b3eb2 wip                  # remove the commit
pick 6d14378 wip again
squash a5481c4 Document div and pow commands    # merge into the line above, edit the combined message
```

| Command | Effect |
|---|---|
| `pick` | Keep the commit |
| `reword` | Keep it, change the message |
| `edit` | Stop so you can change the commit |
| `squash` | Merge into the previous commit; combine the messages |
| `fixup` | Merge into the previous commit; drop this message |
| `drop` | Delete the commit |
| (reorder lines) | Change the order |

For `squash`, Git opens your editor with both messages:

```
# This is a combination of 2 commits.
# This is the 1st commit message:

wip again

# This is the commit message #2:

Document div and pow commands
```

Write the final message. The result:

```
$ git log --oneline main..HEAD
667a4eb Document div and pow commands
f616400 Add pow command
593cacd Add div command

$ git rebase -i --exec "bash test.sh" main     # every commit passes now
Executing: bash test.sh
all tests pass
Executing: bash test.sh
all tests pass
Executing: bash test.sh
all tests pass
Successfully rebased and updated refs/heads/feature/div.
```

### Fix an older commit: `--fixup` and `--autosquash`

```
$ git commit -a --fixup f616400                # f616400 = "Add pow command"
[feature/div 1923c0a] fixup! Add pow command

$ git log --oneline main..HEAD
1923c0a fixup! Add pow command
667a4eb Document div and pow commands
f616400 Add pow command
593cacd Add div command

$ git rebase -i --autosquash main              # rebase.autoSquash=true does this by default
Successfully rebased and updated refs/heads/feature/div.

$ git log --oneline main..HEAD
b204fa4 Document div and pow commands
3bc11cd Add pow command
593cacd Add div command
```

To change an old commit by hand, mark it `edit` (this demo starts from a new lab, so the hashes are the original ones):

```
$ GIT_SEQUENCE_EDITOR="sed -i '' -e '/Add pow command/s/^pick/edit/'" git rebase -i main
Stopped at d72d4ed...  # Add pow command
You can amend the commit now, with

  git commit --amend 

$ echo "debug=off" >> app.conf
$ git commit -a --amend --no-edit
$ git rebase --continue
Successfully rebased and updated refs/heads/feature/div.
```

### Squash the whole branch

```
$ git reset --soft main && git commit -q -m "Add div and pow commands" && git log --oneline main..HEAD && bash test.sh
31bd9b7 Add div and pow commands
all tests pass
```

**Pitfalls**

- WARNING: Rewrite only commits that you have not shared. After a rewrite, push with `--force-with-lease`.
- `fixup` and `squash` merge into the line above. Put them below their target.
- If a rebase goes wrong, run `git rebase --abort`, or `git reset --hard ORIG_HEAD` (section 9).
- With `rebase.updateRefs`, other branches that point into the range move too.

**Try it**

Start from a new lab. Add the comment line `# integer division only` at the end of `calc.sh`. Put this change into the commit "Add div command", not into a new commit. Use one commit command and one rebase command.

<details><summary>Solution</summary>

```
$ printf '# integer division only\n' >> calc.sh
$ git commit -q -a --fixup ":/Add div command"     # ":/text" = the newest commit whose message contains "text"
$ git log --oneline -1
23cb6db fixup! Add div command

$ git rebase -q -i --autosquash main
$ git log --oneline main..HEAD
3b70270 Document div and pow commands
bc716af wip again
69f2578 fix typo
b70afee Add pow command
9d4db1e wip
e652099 Add div command
```

All 6 commits have new hashes, because the first commit changed.

</details>

---

## 11. Find things in history

**Why** You can answer "when did this change?" and "who wrote this?" in seconds.

**When** A bug appears, a setting vanished, or you need to know why code exists.

**Lab** `./lab.sh search`, then `cd git-lab/search/work`. The history has a string that was added and removed, a renamed file, a whitespace-only reformat commit and two authors.

**Demo**

```
$ git log --oneline --grep="div"                     # search commit messages
47f61c0 Add div command

$ git log --oneline -S"legacy_mode"                  # commits that add or remove this exact string
6eacfa7 Remove legacy_mode flag
8712946 Add legacy_mode flag

$ git log --oneline -G"precision=[0-9]"              # commits whose diff matches a regex
baf97e6 Set precision to 3
818e6a7 Add app.conf

$ git log --oneline --author=Teammate
f84bd29 Reformat calc.sh with 4-space indent
47f61c0 Add div command

$ git log --oneline --since=2026-03-03
baf97e6 Set precision to 3
33d1644 Move app.conf to config/
03b2a00 Move usage to lib.sh
f84bd29 Reformat calc.sh with 4-space indent
```

### One file, even after a rename

```
$ git log --oneline -- config/app.conf              # stops at the rename
baf97e6 Set precision to 3
33d1644 Move app.conf to config/

$ git log --oneline --follow -- config/app.conf     # follows the rename
baf97e6 Set precision to 3
33d1644 Move app.conf to config/
6eacfa7 Remove legacy_mode flag
8712946 Add legacy_mode flag
818e6a7 Add app.conf

$ git log -L :div:calc.sh --format="%h %s"          # history of one function
f84bd29 Reformat calc.sh with 4-space indent
...
47f61c0 Add div command
...
```

### Blame

```
$ git blame -L 7,12 calc.sh                          # the reformat commit owns the indented lines
f84bd29 (Teammate 2026-03-03 18:00:00 +0000  7)     echo $(( $1 + $2 ))
953073a (Lab User 2026-03-02 11:00:00 +0000  8) }
953073a (Lab User 2026-03-02 11:00:00 +0000  9) 
acc5c2c (Lab User 2026-03-02 13:00:00 +0000 10) mul() {
f84bd29 (Teammate 2026-03-03 18:00:00 +0000 11)     echo $(( $1 * $2 ))
acc5c2c (Lab User 2026-03-02 13:00:00 +0000 12) }

$ git blame -w -L 7,12 calc.sh                       # -w ignores whitespace changes
953073a (Lab User 2026-03-02 11:00:00 +0000  7)     echo $(( $1 + $2 ))
...

$ git log --format=%H --grep="Reformat" > .git-blame-ignore-revs
$ git blame --ignore-revs-file .git-blame-ignore-revs -L 7,12 calc.sh    # same result, for any change type
$ git config blame.ignoreRevsFile .git-blame-ignore-revs                 # make it permanent in this repository
```

Find the origin of lines that were moved between files:

```
$ git blame -w -C -C -C20 lib.sh                    # -C (up to 3 times): look in other files, in more commits; 20: lower the match threshold
953073a calc.sh (Lab User 2026-03-02 11:00:00 +0000 1) usage() {
47f61c0 calc.sh (Teammate 2026-03-02 16:00:00 +0000 2)     echo "usage: calc.sh add|mul|div A B" >&2
953073a calc.sh (Lab User 2026-03-02 11:00:00 +0000 3)     exit 1
953073a calc.sh (Lab User 2026-03-02 11:00:00 +0000 4) }
```

With the default threshold (40 letters and digits), this small block is not detected. Real code blocks usually are.

### Search file content

```
$ git grep -n "precision"                           # in the working tree
config/app.conf:2:precision=3

$ git grep -n "legacy_mode" HEAD~6                  # at an old commit
HEAD~6:app.conf:4:legacy_mode=true

$ git shortlog -sn HEAD                             # commits per author
    10	Lab User
     2	Teammate
```

**Pitfalls**

- `git shortlog` without a revision reads standard input when it is not in a terminal. In scripts, add `HEAD`.
- `-S` finds commits that change how many times a string occurs. `-G` finds commits with any added or removed line that matches. Use `-S` for "who added or removed this".
- `--follow` works for one file only.
- `git blame` shows the last change of a line, not the first. Use `git log -S` or `-L` to go further back.

**Try it**

1. Who removed `legacy_mode`, and on which day?
2. Find the commit where `app.conf` first appeared, from the new path.

<details><summary>Solution</summary>

```
$ git log -S legacy_mode --format="%h %an %ad %s" --date=short
6eacfa7 Lab User 2026-03-02 Remove legacy_mode flag
8712946 Lab User 2026-03-02 Add legacy_mode flag

$ git log --follow --format="%h %s" -- config/app.conf | tail -1
818e6a7 Add app.conf
```

</details>

---

## 12. Cherry-pick

**Why** Cherry-pick copies one or more commits to another branch.

**When** You port a fix to a release branch.

**Lab** `./lab.sh cherry-pick`, then `cd git-lab/cherry-pick/work`. You are on `release/1.0`. `main` has 5 commits that the release does not have.

**Demo**

```
$ git log --oneline main --not release/1.0
c68945a Document precision
4b216c6 Raise precision to 3
3522b9a Clarify header comment
d1e98e3 Add div command
a200706 Add sub command
```

One commit, with `-x` (adds the source hash to the message):

```
$ git cherry-pick -x main~2
[release/1.0 657f852] Clarify header comment
 1 file changed, 1 insertion(+), 1 deletion(-)

$ git log -1 --format="%h %s%n%b"
657f852 Clarify header comment
(cherry picked from commit 3522b9a8ae9839bc417e5fecafeaac3d4a42138e)
```

A range, `A^..B` (A is the first commit; `^` includes it):

```
$ git cherry-pick main~4^..main~3
[release/1.0 f5cf3e9] Add sub command
[release/1.0 6fc1443] Add div command
```

Copy the changes but do not commit (`-n`):

```
$ git cherry-pick -n main            # main = "Document precision"
$ git status -sb
## release/1.0...origin/release/1.0 [ahead 3]
M  README.md
$ git commit -m "Document precision (picked)"
```

### A conflict

`release/1.0` has `precision=1`. The commit that you pick changes `precision=2` to `precision=3`. Git cannot find the line `precision=2`, so it stops.

```
$ git cherry-pick main~1
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
error: could not apply 4b216c6... Raise precision to 3
hint: After resolving the conflicts, mark them with
hint: "git add/rm <pathspec>", then run
hint: "git cherry-pick --continue".
hint: You can instead skip this commit with "git cherry-pick --skip".
hint: To abort and get back to the state before "git cherry-pick",
hint: run "git cherry-pick --abort".

$ cat app.conf
mode=dev
<<<<<<< HEAD
precision=1
||||||| parent of 4b216c6 (Raise precision to 3)
precision=2
=======
precision=3
>>>>>>> 4b216c6 (Raise precision to 3)
log_level=info

$ printf 'mode=dev\nprecision=3\nlog_level=info\n' > app.conf
$ git add app.conf && git cherry-pick --continue
[release/1.0 107c566] Raise precision to 3
```

Check what you still lack:

```
$ git cherry -v release/1.0 main        # "-" = a matching patch is in release, "+" = not
- a200706d... Add sub command
- d1e98e34... Add div command
- 3522b9a8... Clarify header comment
+ 4b216c6b... Raise precision to 3     # "+": your conflict fix changed the patch
- c68945a6... Document precision
```

**Pitfalls**

- A cherry-pick creates a new commit. Git does not link it to the original, except by the `-x` line.
- If a resolved conflict leaves no change, Git says "The previous cherry-pick is now empty". Run `git cherry-pick --skip`.
- Picking a later commit without its earlier commits can conflict. Pick the range.
- Merging both branches later can show the same change twice. Usually Git handles it.

**Try it**

Copy the commits "Add sub command" and "Add div command" to `release/1.0` as one new commit.

<details><summary>Solution</summary>

```
$ git cherry-pick -n main~4^..main~3 && git commit -q -m "Backport sub and div" && git log --oneline -2
8aaef8e Backport sub and div
47f1991 Lower precision for release
```

</details>

---

## 13. PR workflow with `gh`

**Why** The GitHub CLI `gh` lets you create and review pull requests from the terminal.

**When** You open, check out, review or merge a pull request.

**Lab** `./lab.sh pr-refs`, then `cd git-lab/pr-refs/work`. The remote has a fake pull request: `refs/pull/1/head`. GitHub uses the same name.

**Demo (tested, offline)**

```
$ git ls-remote origin
48a1e2d29ee697e35ba0531d1a75615a114bb8f9	HEAD
48a1e2d29ee697e35ba0531d1a75615a114bb8f9	refs/heads/main
79c63184e433d9d7a83756c20162811a331c2733	refs/pull/1/head

$ git fetch origin pull/1/head:pr-1       # normal "git fetch" does not fetch refs/pull/*
From /path/to/git-lab/pr-refs/origin
 * [new ref]         refs/pull/1/head -> pr-1

$ git switch pr-1
$ git log --oneline main..pr-1
79c6318 Document pow command
23bf8c1 Add pow command

$ git diff main...pr-1 --stat
 README.md | 1 +
 calc.sh   | 7 ++++++-
 2 files changed, 7 insertions(+), 1 deletion(-)

$ bash test.sh
all tests pass

$ git switch main
$ git merge --no-ff --no-edit pr-1
$ git branch -d pr-1
```

Fetch all pull request heads as remote-tracking branches:

```
$ git config --add remote.origin.fetch "+refs/pull/*/head:refs/remotes/origin/pr/*"
$ git fetch
 * [new ref]         refs/pull/1/head -> origin/pr/1

$ git switch --detach origin/pr/1
HEAD is now at 79c6318 Document pow command
```

You can also fetch to a temporary name: `git fetch origin pull/1/head && git switch --detach FETCH_HEAD`.

### `gh` commands

Not tested: needs network and a GitHub account. The names and flags come from the `gh` manual.

```bash
gh auth status                       # Not tested: needs network and a GitHub account.
gh auth login                        # Not tested: needs network and a GitHub account.
gh pr create --fill                  # Not tested: needs network and a GitHub account. Title and body from your commits.
gh pr create --draft --fill          # Not tested: needs network and a GitHub account.
gh pr list                           # Not tested: needs network and a GitHub account.
gh pr checkout 123                   # Not tested: needs network and a GitHub account. Fetches the pull request into a local branch.
gh pr view 123 --web                 # Not tested: needs network and a GitHub account.
gh pr diff 123                       # Not tested: needs network and a GitHub account.
gh pr checks 123                     # Not tested: needs network and a GitHub account. CI status.
gh pr review 123 --approve           # Not tested: needs network and a GitHub account. Also --comment, --request-changes.
gh pr merge 123 --squash --delete-branch   # Not tested: needs network and a GitHub account. Also --merge, --rebase.
```

**Pitfalls**

- `refs/pull/N/head` is the pull request branch. On GitHub, `refs/pull/N/merge` is a test merge. Fetch `head` to review the real commits.
- A pull request from a fork has no branch in your remote. Use the `pull/N/head` ref or `gh pr checkout`.
- `gh pr merge` merges on the server. Run `git switch main && git pull` after it.
- The fake refs in the lab work offline only. They copy the GitHub naming, nothing more.

**Try it**

Test the pull request without a local branch.

<details><summary>Solution</summary>

```
$ git fetch origin pull/1/head && git switch --detach FETCH_HEAD && bash test.sh
 * branch            refs/pull/1/head -> FETCH_HEAD
HEAD is now at 79c6318 Document pow command
all tests pass
```

</details>

---

## 14. Power tools

### 14.1 Worktree: a hotfix while you work

**Why** A worktree gives a second working tree for another branch. Your unfinished work stays in place. No stash is needed.

**Lab** `./lab.sh worktree`, then `cd git-lab/worktree/work`. You are on `feature/div` with uncommitted changes. `main` has a typo in the README.

```
$ git status -sb
## feature/div
 M calc.sh
?? todo.txt

$ git worktree add ../hotfix -b hotfix/readme-typo origin/main
Preparing worktree (new branch 'hotfix/readme-typo')
branch 'hotfix/readme-typo' set up to track 'origin/main'.
HEAD is now at e7996b7 Add test hint to README

$ git worktree list
/path/to/git-lab/worktree/work   e542dee [feature/div]
/path/to/git-lab/worktree/hotfix e7996b7 [hotfix/readme-typo]

$ cd ../hotfix
$ sed -i '' 's/chek/check/' README.md          # macOS sed; on Linux use: sed -i
$ git commit -q -am "Fix typo in README" && git push -u origin hotfix/readme-typo
 * [new branch]      hotfix/readme-typo -> hotfix/readme-typo

$ cd ../work && git status -sb                 # your work is untouched
## feature/div
 M calc.sh
?? todo.txt

$ git worktree remove ../hotfix
```

Pitfall: Git does not let two worktrees use the same branch.

### 14.2 Bisect: find the commit that broke something

**Why** Bisect does a binary search through history.

**Lab** `./lab.sh bisect`, then `cd git-lab/bisect/work`. There are 12 commits. The tag `v1.0` is a good commit. `bash test.sh` fails when the bug exists.

```
$ bash test.sh; echo "exit=$?"
FAIL: calc.sh mul 2 3 gave [5], want [6]
exit=1

$ git bisect start HEAD v1.0             # bad = HEAD, good = v1.0
Bisecting: 3 revisions left to test after this (roughly 2 steps)
[2c3d59e855aa86c1ec68cf1640fad034232eefbd] Tidy arithmetic helpers

$ bash test.sh; echo "exit=$?"
FAIL: calc.sh mul 2 3 gave [5], want [6]
exit=1
$ git bisect bad
Bisecting: 0 revisions left to test after this (roughly 1 step)
[bf6b837a738a1038be1792fafa23fdeb6e87c06e] Add div command

$ bash test.sh; echo "exit=$?"
all tests pass
exit=0
$ git bisect good
2c3d59e855aa86c1ec68cf1640fad034232eefbd is the first 'bad' commit
...
    Tidy arithmetic helpers

$ git bisect reset                       # go back to your branch
```

Let Git run the test (exit 0 = good, 1 to 127 except 125 = bad, 125 = skip):

```
$ git bisect start HEAD v1.0
$ git bisect run bash test.sh
running 'bash' 'test.sh'
FAIL: calc.sh mul 2 3 gave [5], want [6]
Bisecting: 0 revisions left to test after this (roughly 1 step)
[bf6b837a738a1038be1792fafa23fdeb6e87c06e] Add div command
running 'bash' 'test.sh'
all tests pass
2c3d59e855aa86c1ec68cf1640fad034232eefbd is the first 'bad' commit
bisect found first 'bad' commit
$ git bisect reset
```

Pitfalls: bisect needs a clean working tree. Run `git bisect reset` when you finish. Use `git bisect skip` for a commit that you cannot test.

### 14.3 Rerere: reuse conflict resolutions

**Why** Rerere ("reuse recorded resolution") remembers how you resolved a conflict and applies it the next time. This helps when you rebase the same branch again and again.

**Lab** `./lab.sh rerere`, then `cd git-lab/rerere/work`.

```
$ git config rerere.enabled true          # already in section 0 if you set it globally
$ git merge feature/div
CONFLICT (content): Merge conflict in app.conf
Recorded preimage for 'app.conf'
$ printf 'mode=dev\nprecision=4\nlog_level=info\n' > app.conf
$ git add app.conf && git commit --no-edit
Recorded resolution for 'app.conf'.
[main 7c06be8] Merge branch 'feature/div'

$ git reset --hard HEAD~1                 # WARNING: practice only. Undo the merge.
$ git merge feature/div
CONFLICT (content): Merge conflict in app.conf
Resolved 'app.conf' using previous resolution.
$ git status -sb
## main...origin/main
UU app.conf
M  calc.sh
```

Rerere fills in the file, but it does not stage it. Check the file, then `git add` it. If the old resolution was wrong, run `git rerere forget app.conf`.

To let rerere also stage the file, set `rerere.autoUpdate`:

```
$ git merge --abort                       # leave the merge from above
$ git -c rerere.autoUpdate=true merge feature/div
Auto-merging app.conf
CONFLICT (content): Merge conflict in app.conf
Staged 'app.conf' using previous resolution.
Automatic merge failed; fix conflicts and then commit the result.
$ git status -sb
## main...origin/main
M  app.conf
M  calc.sh
```

Then check the result with `git diff --staged` and run `git commit --no-edit`.

### 14.4 Range-diff: compare two versions of a branch

**Why** After a rebase, `range-diff` shows what changed between the old and the new commits.

Use the rebase flow from section 7 (`./lab.sh update-branch`). After `git rebase --continue`:

```
$ git range-diff origin/main ORIG_HEAD HEAD
1:  5f67f72 = 1:  8c88b1a Add div command
2:  cc654ed < -:  ------- Raise precision to 4
-:  ------- > 2:  dc14e44 Raise precision to 4
```

`=` means the commit has the same patch. `!` means the patch changed. `<` and `>` mean a commit exists on one side only. (Here the conflict resolution changed the second commit, so it shows as removed and added.) Use `git range-diff main old-tip new-tip` to review a force-pushed pull request. The force-push output gives you both tips: `+ cc654ed...dc14e44` means `git range-diff origin/main cc654ed dc14e44`.

### 14.5 Tags

**Why** A tag is a fixed name for a commit, mostly for releases.

**Lab** `./lab.sh tags`, then `cd git-lab/tags/work`.

```
$ git tag -n
v0.1            Add app.conf
v1.0            Release 1.0

$ git cat-file -t v0.1; git cat-file -t v1.0
commit                      # lightweight tag: only a name
tag                         # annotated tag: its own object with tagger, date and message

$ git describe              # nearest annotated tag, number of commits since, abbreviated hash
v1.0-3-gbfbb5e8

$ git describe --match "v0*"
fatal: No annotated tags can describe 'bfbb5e84ef91cee963592edf817231e89b100005'.
However, there were unannotated tags: try --tags.

$ git describe --tags --match "v0*"
v0.1-5-gbfbb5e8

$ git tag -a v1.1 -m "Release 1.1"     # create an annotated tag (use this for releases)
$ git tag v1.1-rc1 HEAD~1              # create a lightweight tag on another commit
$ git push origin v1.1                 # push one tag; "git push" never pushes tags alone
 * [new tag]         v1.1 -> v1.1
$ git push --follow-tags               # push commits plus the annotated tags that point to them

$ git push --tags                      # pushes ALL tags, also the lightweight ones
$ git tag -d v1.1-rc1                  # delete locally
$ git push origin --delete v1.1-rc1    # delete on the remote
 - [deleted]         v1.1-rc1

$ git log --oneline v1.0..v1.1
bfbb5e8 Update README
d1e98e3 Add div command
a200706 Add sub command
```

Pitfalls: do not move a published tag. Others will not see the new place. Use `git tag --sort=-creatordate` or `git config tag.sort -version:refname` to sort tags.

### 14.6 Clean

`git clean` deletes untracked files. Always run a dry run first (`-n`). Lab: `./lab.sh config`.

```
$ git clean -nd           # untracked files and folders (not ignored)
Would remove .DS_Store
Would remove secrets.local

$ git clean -ndX          # only ignored files
Would remove build/

$ git clean -ndx          # both
Would remove .DS_Store
Would remove build/
Would remove secrets.local

$ git clean -fdX          # WARNING: deletes the ignored files. No undo.
Removing build/
```

**Try it**

1. Find the first bad commit with `bisect run` and an inline command, without `test.sh`.
2. Open the tag `v1.0` in a second working tree, look at it, and remove it.

<details><summary>Solution</summary>

```
$ git bisect start HEAD v1.0
$ git bisect run sh -c '[ "$(bash calc.sh mul 2 3)" = 6 ]'
...
bisect found first 'bad' commit
$ git bisect reset

$ git worktree add --detach ../v1 v1.0 && ls ../v1 | head -3 && git worktree remove ../v1
Preparing worktree (detached HEAD 48a1e2d)
HEAD is now at 48a1e2d Add test.sh
README.md
app.conf
calc.sh
```

</details>

---

## 15. Hooks and signing

### 15.1 Hooks

**Why** A hook is a script that Git runs at an event. Use hooks to stop bad commits early.

**When** You want a quick check before each commit or each commit message.

**Lab** `./lab.sh hooks`, then `cd git-lab/hooks/work`. The folder `.githooks/` holds two scripts. Git does not use it until you configure it.

```
$ cat .githooks/pre-commit
#!/usr/bin/env bash
# pre-commit: block DEBUG lines and shell syntax errors in staged files
set -euo pipefail
if git diff --cached -U0 | grep -E '^\+.*DEBUG' >/dev/null; then
  echo "pre-commit: remove DEBUG lines before you commit" >&2
  exit 1
fi
while IFS= read -r f; do
  bash -n "$f" || { echo "pre-commit: syntax error in $f" >&2; exit 1; }
done < <(git diff --cached --name-only --diff-filter=ACM -- '*.sh')

$ cat .githooks/commit-msg
#!/usr/bin/env bash
# commit-msg: first line has at most 72 characters and does not start with "wip"
first=$(head -n 1 "$1")
if (( ${#first} > 72 )); then
  echo "commit-msg: first line has more than 72 characters" >&2
  exit 1
fi
if [[ $first =~ ^[Ww][Ii][Pp] ]]; then
  echo "commit-msg: do not commit WIP messages" >&2
  exit 1
fi
```

A hook must be executable. A non-zero exit stops the action. `pre-commit` runs before Git asks for the message. `commit-msg` gets the path of the message file as `$1`.

```
$ git config core.hooksPath .githooks       # shared hooks: the folder is in the repository
$ echo 'echo "DEBUG: here"' >> calc.sh
$ git commit -am "Add debug output"
pre-commit: remove DEBUG lines before you commit

$ git status -sb                            # nothing was committed
## main...origin/main
 M calc.sh

$ git restore calc.sh                       # remove the DEBUG line
$ echo 'echo oops (' > broken.sh
$ git add broken.sh && git commit -m "Add broken script"
broken.sh: line 1: syntax error near unexpected token `('
pre-commit: syntax error in broken.sh

$ git rm -q --cached broken.sh && rm broken.sh
$ echo "x" >> README.md
$ git commit -am "wip: readme"
commit-msg: do not commit WIP messages

$ git commit -am "Update README"
[main d5c7945] Update README
```

Skip hooks when you must (the check is not run):

```
$ echo "y" >> README.md
$ git commit --no-verify -am "wip: skip hooks"
[main 15841fa] wip: skip hooks
```

A personal hook goes in `.git/hooks/` and is not shared. Git uses `.git/hooks/` only when `core.hooksPath` is not set, so remove the setting first:

```
$ git config --unset core.hooksPath
$ printf '#!/usr/bin/env bash\necho "pre-push: running tests"\nbash ./test.sh\n' > .git/hooks/pre-push
$ chmod +x .git/hooks/pre-push
$ git push
pre-push: running tests
all tests pass
To /path/to/git-lab/hooks/origin.git
   9111236..15841fa  main -> main
```

`git hook list <event>` shows which hooks Git will run.

Pitfalls: `core.hooksPath` replaces `.git/hooks` completely. When it is set, Git ignores every hook in `.git/hooks`. `.git/hooks` is not part of a clone. Share hooks with a tracked folder and `core.hooksPath` (each person runs the config command once). `--no-verify` skips `pre-commit` and `commit-msg`. CI must still run the same checks.

### 15.2 SSH commit signing

**Why** A signature shows that you made the commit.

**Lab** `./lab.sh signing`, then `cd git-lab/signing/work`. The folder `git-lab/signing/keys` has a throwaway key pair `lab_signing_key` and an `allowed_signers` file. Use it only for this lab.

```
$ git config gpg.format ssh
$ git config user.signingkey "$PWD/../keys/lab_signing_key.pub"      # the public key file
$ git config gpg.ssh.allowedSignersFile "$PWD/../keys/allowed_signers"   # who you trust, for verification
$ git config commit.gpgsign true                                      # sign every commit

$ echo "x" >> README.md
$ git commit -am "Signed change"
[main 5b8b4e3] Signed change

$ git log --show-signature -1
commit 5b8b4e373a784b5ba6eb8eebd872b153c3ca9847
Good "git" signature for lab@example.com with ED25519 key SHA256:c2zS8GDmPtuBC0ogSJUSl1gnBWz7qwnkh7FfnZSBD7Q
Author: Lab User <lab@example.com>
...

$ git log --format="%h %G? %GS" -3         # G = good, N = not signed, B = bad
5b8b4e3 G lab@example.com
48a1e2d N 
acc5c2c N 

$ git verify-commit HEAD
Good "git" signature for lab@example.com with ED25519 key SHA256:c2zS8GDmPtuBC0ogSJUSl1gnBWz7qwnkh7FfnZSBD7Q

$ git commit --allow-empty -m "Unsigned on purpose" --no-gpg-sign

$ git tag -s v1.0 -m "Signed tag"
$ git tag -v v1.0
Good "git" signature for lab@example.com with ED25519 key SHA256:c2zS8GDmPtuBC0ogSJUSl1gnBWz7qwnkh7FfnZSBD7Q
```

For your own use, point `user.signingkey` at your real public key (for example `~/.ssh/id_ed25519.pub`) and add your email and key to your own `allowed_signers` file. The format of a line is `<email> namespaces="git" <key type> <key>`. Also upload the public key to your Git host as a "signing key" so the host shows "Verified". (Host side: not tested.)

Pitfalls: if your key has a passphrase, load it into `ssh-agent`, or signing waits for input. Without `allowedSignersFile`, `--show-signature` cannot verify and shows an error. Do not use the lab key for real work.

**Try it**

1. Make the hook `commit-msg` reject a first line that ends with a period.
2. Check that your last commit has a good signature.

<details><summary>Solution</summary>

```
$ printf '%s\n' 'if [[ $first == *. ]]; then echo "commit-msg: no period at the end" >&2; exit 1; fi' >> .githooks/commit-msg
$ git config core.hooksPath .githooks
$ echo "z" >> README.md
$ git commit -am "Update README."
commit-msg: no period at the end
$ git commit -q -am "Update README" && git log --oneline -1
dc0e610 Update README
```

For signing, after the demo above: `git log --format="%h %G?" -1` prints `G` for a signed commit.

</details>

---

## 16. Quick reference

| Situation | Command | Section |
|---|---|---|
| Set up a new computer | `git config --global ...` | 0 |
| What changed? | `git st`, `git diff`, `git diff --staged` | 1 |
| What does my branch add? | `git diff main...HEAD`, `git log main..HEAD` | 1 |
| Stage part of a file | `git add -p` | 2 |
| Unstage | `git restore --staged <file>` | 2 |
| Discard file changes (WARNING) | `git restore <file>` | 2 |
| New branch / previous branch | `git switch -c <name>` / `git switch -` | 3 |
| Delete merged / unmerged branch | `git branch -d` / `-D` (WARNING) | 3 |
| Get remote news safely | `git fetch`, `git pull --ff-only` | 4 |
| Push a new branch | `git push` (with `autoSetupRemote`) or `git push -u origin <b>` | 4 |
| Push after a rewrite | `git push --force-with-lease --force-if-includes` | 4 |
| Delete a remote branch | `git push origin --delete <b>` | 4 |
| Fix last commit message or content | `git commit --amend` | 5 |
| Undo last commit, keep work | `git reset --soft HEAD~1` | 5 |
| Park work | `git stash push -u -m "..."`, `git stash pop` | 6 |
| Update my branch | `git merge origin/main` or `git rebase origin/main` | 7 |
| In a rebase: keep the upstream side / keep my commit's side | `git restore --ours <file>` / `git restore --theirs <file>` | 7 |
| Stop a merge / rebase | `git merge --abort` / `git rebase --abort` | 7 |
| Undo a pushed commit | `git revert <commit>` (`-m 1` for a merge) | 8 |
| Delete untracked files | `git clean -nd`, then `-fd` (WARNING) | 8 |
| Recover lost commits | `git reflog`, `git reset --hard ORIG_HEAD` | 9 |
| Clean up commits | `git rebase -i <base>`, `--autosquash`, `--exec` | 10 |
| Find when a string changed | `git log -S"text"`, `-G"regex"` | 11 |
| History of a file / function | `git log --follow -- <file>`, `git log -L :<fn>:<file>` | 11 |
| Who wrote this line | `git blame -w -L a,b <file>` | 11 |
| Copy a commit | `git cherry-pick -x <commit>` | 12 |
| Review a pull request offline | `git fetch origin pull/N/head:pr-N` | 13 |
| Second working tree | `git worktree add ../x -b <branch> origin/main` | 14 |
| Find the commit that broke it | `git bisect start HEAD <good>`, `git bisect run <cmd>` | 14 |
| Compare before and after rebase | `git range-diff origin/main ORIG_HEAD HEAD` | 14 |
| Release name | `git tag -a v1.0 -m "..."`, `git push --follow-tags` | 14 |
| Run checks before commit | `core.hooksPath` + `.githooks/pre-commit` | 15 |
| Sign commits with SSH | `gpg.format ssh`, `user.signingkey`, `commit.gpgsign true` | 15 |
