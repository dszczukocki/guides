# Bash and Linux

Almost every backend system runs on Linux, and Bash is the glue between its parts. A developer who writes safe scripts and can find the cause of a slow server is useful in every team. The three projects below start with safe scripting, move to day-to-day operations tooling, and end with kernel-level performance tracing. These projects teach the habits that make scripts safe and the tools that make Linux observable.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Idempotent dotfiles and machine bootstrapper](#1-idempotent-dotfiles-and-machine-bootstrapper) | S | ★★☆ | Bash 5, strict mode, idempotency, dry-run, traps, ShellCheck, bats, portability |
| 2 | [Ops toolkit in Bash](#2-ops-toolkit-in-bash) | M | ★★☆ | `flock`, signals, systemd timers, rollback, `set -e` pitfalls, CI |
| 3 | [Linux performance and eBPF tracing lab](#3-linux-performance-and-ebpf-tracing-lab) | L | ★★★ | USE method, `perf`, flame graphs, off-CPU analysis, `bpftrace`, libbpf or Aya |

Recommended order: 1, 2, then 3. Projects 1 and 2 are scripting projects and share tools (ShellCheck, bats). Project 3 needs a Linux VM and is independent of the first two.

## Related guides in this repository

- [Bash 5 Practical Guide](../programming/bash/Bash%205%20Practical%20Guide.md) — language features used in all three projects.
- [Bash Common Pitfalls](../programming/bash/Bash%20Common%20Pitfalls.md) — read this before project 1 and again before project 2.
- [Bash Toolbox](../programming/bash/Bash%20Toolbox.md) and [bash5-template.sh](../programming/bash/bash5-template.sh) — a script template you can start from.
- [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md) — useful in project 3 for the optional histogram metric in step 9.

---

## 1. Idempotent dotfiles and machine bootstrapper

**Size:** S · **Difficulty:** ★★☆ · **Prerequisites:** Basic Bash and Git. Read the pitfalls guide listed above. A Linux VM or container is useful for tests, but not required. To fit two days, test one platform first and add the second platform later.

### Description
Build one repository that configures a new machine from nothing. A single command (`./bootstrap.sh`) installs a list of packages, links your dotfiles (shell, Git, editor config) into `$HOME`, and sets a few system defaults. You can run it twice, ten times, or after a failure, and the result is always the same. This property is called **idempotency**. The script runs on macOS (Apple Silicon, Homebrew) and on Debian/Ubuntu Linux (apt).

This problem exists in every team. New laptops, CI images, and VPS servers all need the same setup. Industry tools solve it at different scales: `chezmoi` and GNU Stow for dotfiles, the thoughtbot `laptop` script for macOS, and Ansible for fleets. You build a small version, so you understand what these tools do for you.

### Why this project is worth it
- You learn what idempotency means in practice. Each step first checks the current state, and only then changes it. This is the same idea as the "desired state" in Kubernetes and in Ansible.
- You learn safe Bash: strict mode, quoting, `trap` for cleanup, and the exact places where strict mode does not protect you.
- You meet portability problems early. macOS ships Bash 3.2 (old licence reasons), `sed` and `date` behave differently on BSD and GNU, and `readlink -f` is missing on older macOS.
- You build the habit of testing shell code (bats) and linting it (ShellCheck). Few developers do this, so it is a visible quality signal in a portfolio.

### Suggested tech stack
- Bash 5 — on macOS install it with Homebrew. The shebang is `#!/usr/bin/env bash`, so the script finds the Homebrew version.
- ShellCheck — static analysis that finds quoting bugs and many other common errors.
- bats-core — a test framework for Bash. Use `bats-assert` and `bats-support` for readable assertions.
- shfmt — formatter, so the style is not a topic in review.
- Homebrew (macOS) and apt (Debian/Ubuntu) — the two package managers you support.
- A throwaway Linux environment (Lima, OrbStack or Multipass VM) — a clean machine to test on.

### Expected outcomes
- A repository with `bootstrap.sh`, a `packages` file per platform, and a `dotfiles/` directory.
- `./bootstrap.sh --dry-run` prints every action and changes nothing.
- A second real run prints "already done" for each step and changes nothing.
- A bats test suite that runs against a fake `$HOME` in a temporary directory. ShellCheck reports no warnings.
- At the end you can explain: why idempotent scripts are safe to re-run, what `set -euo pipefail` does and what it does not do, why `trap ... EXIT` is better than cleanup at the end of the script, and how you detect the operating system without breaking on either platform.

### Plan of actions
1. **[Mandatory]** Create the script skeleton from the template in this repository. Add `set -Eeuo pipefail`, a `log` function that writes to stderr, a `die` function, and OS detection with `uname -s` (`Darwin` or `Linux`). — done when the script prints the detected OS and `shellcheck bootstrap.sh` is clean.
2. **[Mandatory]** Add a `run` wrapper. Every state-changing command goes through `run`. In `--dry-run` mode, `run` prints the command and does not execute it. Print it with `printf '%q '`, so that arguments with spaces stay visible. — done when a `run` call in `--dry-run` mode only prints the command and a `run` call in normal mode executes it. (You check the full dry-run on a VM in step 7.)
3. **[Mandatory]** Write the symlink step (`link_file`). For each file in `dotfiles/`, create a link in `$HOME`. Three cases: link does not exist (create it), link already points to the right file (do nothing), a different file exists (move it to a timestamped backup directory, then link). Also write the helper `ensure_line_in_file`, which adds a line to a file (for example `~/.zshrc`) exactly once. — done when a bats test covers all three link cases in a fake `$HOME` and a second call of `ensure_line_in_file` does not change the file.
4. **[Mandatory]** Write the package step. Read the package list for the current OS. Install only the packages that are missing (`brew list --formula`, `dpkg -s`). On Linux, use `sudo` only for the install command. — done when a second run installs nothing.
5. **[Mandatory]** Add a lock and cleanup. Take a lock with `mkdir` on a lock directory (`flock` is not on macOS) and refuse to start when the lock exists. Create a temporary directory with `mktemp -d`. Register `trap cleanup EXIT` only after the lock is taken, so that an instance that refuses to start does not remove the lock of the first instance. The trap removes the temporary directory and the lock. A `kill -9` leaves a stale lock directory, so print its path in the refusal message. Make the script refuse to run as root on macOS. — done when pressing Ctrl-C during a run leaves no temporary files.
6. **[Mandatory]** Write bats tests for the helper functions (`link_file`, `ensure_line_in_file`, OS detection). Source the script without running `main`: use the guard `if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi`. — done when `bats test/` passes locally.
7. **[Mandatory]** Run the full bootstrap in a fresh Linux VM or container, twice. Compare the file system state after run 1 and run 2. — done when run 2 changes no files.
8. **[Optional]** Add a managed block with begin/end markers (for example in `~/.zshrc`) that you can replace on each run. Build it on `ensure_line_in_file` from step 3.
9. **[Optional]** Add a GitHub Actions workflow that runs ShellCheck and bats on `ubuntu-latest` and `macos-latest`.
10. **[Optional]** Compare with `chezmoi`: migrate your dotfiles to it for one day. Write down which of your features it already has.

### Pitfalls and tips
- `set -e` is not a safety net. Bash ignores it inside `if` conditions and in `&&`/`||` lists. `set -e` is also ignored in every command inside a function when the function call is in such a context. Treat it as a help, and check critical commands explicitly (`cmd || die "message"`).
- `set -u` fails on an empty array with older Bash (3.2 on macOS, and 4.3 and older). If the script must run on system Bash, avoid empty arrays, or require Bash 5 and check `BASH_VERSINFO` at the top. Pick one rule and test it.
- `pipefail` changes the exit code of a pipe. `grep -q` in a pipe can close the pipe early, so the left side gets SIGPIPE and the pipe fails. Test such pipes on purpose.
- Idempotency means "check, then change". Do not rely on a command that fails when the state exists (`mkdir` without `-p`, `ln -s` without checking). Use `ln -sfn` only after you have decided that replacement is correct.
- Quote every variable expansion. A path with a space in `$HOME` (this happens) breaks unquoted code. ShellCheck finds most of these cases.
- Never pipe a download directly to a shell without a checksum or a pinned version. For third-party installers, download to a file, verify, then run.

### Stretch goals
- Add a `--verify` mode that only checks the state and returns exit code 1 when anything differs (drift detection).
- Add secrets handling with `age` or `sops`: encrypted files in the repository, decrypted at bootstrap.
- Write the same step list as an Ansible playbook. Compare size and readability.

---

## 2. Ops toolkit in Bash

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** [Project 1](#1-idempotent-dotfiles-and-machine-bootstrapper) (ShellCheck, bats, strict mode). A Linux VM with systemd (Ubuntu or Debian in Lima, OrbStack, UTM or Multipass). Container-only tests are not enough for systemd.

### Description
Build a small set of production-style scripts and run them on a Linux VM under systemd. The toolkit has four tools:

1. `logclean` — rotates and deletes old application logs by age and by total size, with a dry-run mode.
2. `healthcheck` — checks disk space, inode usage, available memory, and one HTTP endpoint. It exits with a distinct code per severity (0 OK, 1 warning, 2 critical) and sends an alert (a webhook or a mail command).
3. `deploy` — deploys a release directory with a symlink switch (`releases/<id>` and `current`), a health check after the switch, and an automatic rollback when the check fails. Only one deploy can run at a time (`flock`).
4. systemd service and timer units that run `logclean` and `healthcheck` on a schedule.

This is what many small teams run on their servers every day. Mature tools exist for the same jobs (`logrotate`, Prometheus node_exporter and Alertmanager, Capistrano-style deploys), and the project teaches you how they work. After the project, you can also tell when a Bash script is the wrong tool.

### Why this project is worth it
- You learn the failure modes of unattended scripts: two copies running at once, a half-finished deploy, a full disk during a write, a script killed by a signal.
- You learn the systemd timer model, which replaces cron on modern Linux. Timers give you logs in `journalctl`, dependency control, and "run after missed start" behaviour.
- You learn atomic deploy by symlink swap. The same idea is behind blue/green deploys and Kubernetes rollouts.
- You learn when Bash stops being a good choice. Parsing, retries with complex state, and data structures are all weak points. This judgment is valuable in design reviews.

### Suggested tech stack
- Bash 5 with the project 1 template, ShellCheck, shfmt, bats-core.
- `flock(1)` from util-linux — a lock tied to a file descriptor, released by the kernel when the process ends, even after `kill -9`. A `mkdir`-based lock is the portable fallback, but it can stay after a crash.
- systemd service and timer units — `OnCalendar=`, `Persistent=true`, `RandomizedDelaySec=`. Validate times with `systemd-analyze calendar`.
- `systemd-analyze verify` and `journalctl -u` — check units and read logs.
- `logger` — send script messages to the journal with a tag.
- `curl --fail --max-time` — the health probe.
- A tiny test web service (for example `python3 -m http.server`, or any app of yours) as the deploy target.
- GitHub Actions — run ShellCheck and bats on every push.

### Expected outcomes
- Three scripts, four unit files, and an install script (or Makefile target) that copies them to the VM.
- `systemctl list-timers` shows your two timers. A missed run happens after the VM is off across the scheduled time. `Persistent=true` works only for `OnCalendar=` timers, so it does not apply to a `healthcheck` timer that uses `OnBootSec=`/`OnUnitActiveSec=`. To test: set a temporary `OnCalendar=` a few minutes ahead, stop the VM before that time, start it after, and check `LAST` in `systemctl list-timers`.
- A deploy of a bad release (the health check fails) switches back to the previous release automatically. The test proves this.
- A second `deploy` started during the first one exits at once with a clear message.
- A CI workflow that runs ShellCheck and bats.
- At the end you can explain: how `flock` differs from a PID file, which signals a script can catch (and `SIGKILL` cannot), why `trap` on `ERR` and on `EXIT` have different purposes, how systemd timers differ from cron, and which `set -e` cases do not abort the script.

### Plan of actions
1. **[Mandatory]** Create the repository layout (`bin/`, `lib/common.sh`, `systemd/`, `test/`). Put `log`, `die`, `require_cmd`, and a lock helper in `lib/common.sh`. — done when `shellcheck -x bin/* lib/*` is clean.
2. **[Mandatory]** Write `logclean`. Process only rotated files, or use `copytruncate` or a reopen signal for files that an application still writes to (compressing an open file loses data). Do the work in this order: compress files older than M days with `gzip`, delete files older than N days with `find ... -mtime` (N > M), then delete the oldest files until the directory is below a size limit. Add `--dry-run`. — done when a bats test with a generated tree of old and new files deletes exactly the expected files.
3. **[Mandatory]** Write `healthcheck`. Check disk (`df -P`), inodes (`df -Pi`), memory (`/proc/meminfo`, field `MemAvailable`), and one URL. Use thresholds from a config file. Add the alert (a webhook with `curl`, or a mail command) for severity 1 and 2, and test it with a stub in `PATH`. Return exit code 0, 1, or 2, and print one line per check. — done when tests with fake `df` output (a function or a stub in `PATH`) cover all three severities.
4. **[Mandatory]** Write `deploy` with the symlink layout. Steps: take the lock with `flock -n`, unpack the release to `releases/<id>`, switch `current` atomically (create a temporary link, then `mv -T`), restart the service, run the health check with retries. If the check fails, switch `current` back to the previous release. — done when a test deploys a good release, then a bad one, and `current` points to the good one.
5. **[Mandatory]** Handle signals. Add `trap` for `INT` and `TERM` that logs the event and then exits (for example `exit 143` for `TERM`), and an `EXIT` trap that removes temporary files. Make `deploy` roll back if it receives `TERM` during the switch. Add a test hook, for example an environment variable `DEPLOY_TEST_SLEEP` that adds a `sleep` between the switch phases, so the test is deterministic. Bash runs a trap only after the foreground child ends, so use `sleep N & wait $!` in the hook. — done when a test sends `TERM` to a running `deploy` (with the hook active) and the final state is consistent.
6. **[Mandatory]** Write the systemd units. A `logclean.service` of type `oneshot` and a `logclean.timer` with `OnCalendar=daily` and `Persistent=true`. The same for `healthcheck` every 5 minutes (`OnCalendar=*:0/5`, or `OnBootSec=` plus `OnUnitActiveSec=5min`). Add basic hardening options such as `ProtectSystem=strict`, `PrivateTmp=true` and `ReadWritePaths=`. With `ProtectSystem=strict`, the file system is read-only. If you do the optional state file in step 8, add `StateDirectory=` or a `ReadWritePaths=` entry for it. — done when `systemd-analyze verify` passes and `journalctl -u healthcheck` shows output after a manual `systemctl start`.
7. **[Mandatory]** Add CI. The workflow runs ShellCheck, shfmt in check mode, and bats. — done when a deliberately broken quote makes the workflow fail.
8. **[Optional]** Add alert de-duplication in `healthcheck`: store the last state in a file and alert only on a change (OK to critical, critical to OK).
9. **[Optional]** Write a note that compares your timers with cron: logging, missed runs, overlap protection, environment. Add `systemd-analyze security` output for your service and reduce the exposure score.
10. **[Optional]** Rewrite `healthcheck` in Go or Python. Compare code size, test effort, and run time. Write down when you would pick each language.

### Pitfalls and tips
- Use `flock` on a file descriptor (`exec 9>/var/lock/deploy.lock; flock -n 9 || die "deploy already running"`). A PID file can stay after a crash, and checking "is this PID alive" has a race. The kernel releases the `flock` lock when the process dies. Note that `flock` is not installed on macOS by default, so run these tests in the Linux VM.
- A child process inherits the lock file descriptor. A background child that outlives the script can keep the lock. Close the descriptor for long-lived children.
- Switch a symlink atomically: `ln -sfn` does not guarantee an atomic replace. Create `current.tmp` and run `mv -T current.tmp current`. The `rename` system call is atomic on the same file system.
- `set -e` does not stop the script when a failing command is in an `if`, in a `&&` or `||` list (except the last command), or after `!`. In `local x=$(cmd)`, the exit code of `cmd` is lost: declare and assign in two lines.
- `$?` after a pipe shows only the last command, unless `pipefail` is on. Check `PIPESTATUS` when you need each part.
- `SIGKILL` and `SIGSTOP` cannot be caught. A script must be safe if it dies at any line. Design every step so that the next run can detect and repair a half-finished state (for example, a leftover `current.tmp`).
- A timer service starts with a clean environment and not your login shell. `PATH` is short, there is no `HOME` for some units, and there is no terminal. Set what you need in the unit and use absolute paths in scripts.
- Test destructive scripts with a path guard. Refuse to run when the target directory is empty, `/`, or not under an expected prefix. `rm -rf "$dir/"*` with an empty `$dir` is a famous incident class (the Steam for Linux bug is one example). GNU `rm` blocks `rm -rf /` by default, but not this case. `set -u` and `${dir:?}` prevent it.

### Stretch goals
- Add a Prometheus textfile collector output: `healthcheck` writes a `.prom` file that node_exporter reads. See the [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md).
- Add a `systemd` path unit that triggers `deploy` when a new release file appears.
- Run the toolkit in a systemd-based container image and test with a real `systemctl` call.

---

## 3. Linux performance and eBPF tracing lab

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** [Project 2](#2-ops-toolkit-in-bash) is helpful. You need a Linux VM with root access and a recent kernel (a current Ubuntu LTS or Fedora). On Apple Silicon use an aarch64 VM with a stock Ubuntu kernel (Lima, UTM or Multipass). Do not use OrbStack Linux machines for this project: they run a custom shared kernel, and `linux-tools-$(uname -r)` usually does not exist for it, so `perf` can fail. Use a real VM: containers share the host kernel and often block `perf` and eBPF. For the final tool, basic C (for libbpf) or basic Rust (for Aya). Knowledge of one language from your other projects is enough. Java learners: see the reuse and platform-thread notes in the Description.

### Description
You get a small service with planted performance problems, and you find each problem with measurement. You do not guess.

**How this differs from the Java JFR clinic.** [JFR and GC tuning clinic](java.md#5-jfr-and-gc-tuning-clinic) shows the runtime view: JFR events, GC logs, heap and JVM locks. This lab shows the OS and kernel view: the USE method, off-CPU time, block I/O, run-queue latency and eBPF. The planted problems overlap (the allocation-heavy hot loop serves as the CPU problem, lock contention, slow call), so a Java learner should reuse the service from that project and add one endpoint with `fsync` on each request. That clinic fixes its planted problems in its steps 3-5, so go back to the commit from before the fixes (or put the problems behind flags). Otherwise the endpoints have no problems left to find. Run the reused service on platform threads: for `HttpServer`, call `setExecutor(Executors.newFixedThreadPool(N))`. Do not use the virtual-thread server from java.md project 1: virtual threads move between OS threads, so the thread-ID key in step 8 breaks. The default `HttpServer` executor has one thread, so the lock endpoint shows no contention. Then compare the JFR evidence with the `perf` and eBPF evidence for the same problem. Focus your effort on the kernel-specific problems: `fsync` and block I/O, off-CPU waits, and run-queue latency. Do not build a second Java service. First you use classic tools (`top`, `vmstat`, `iostat`, `pidstat`, `ss`) with the **USE method** (Utilisation, Saturation, Errors for every resource). Then you use `perf` to record CPU stacks and draw flame graphs. Then you use `bpftrace` one-liners to look at things the classic tools cannot show: off-CPU time, block I/O latency, syscall counts, and TCP retransmits. At the end you write one small eBPF program with libbpf (C) or Aya (Rust) that shows a latency histogram per HTTP endpoint.

The planted service has four problems, one at a time: a CPU hot loop, lock contention that makes threads wait, slow disk writes caused by `fsync` on each request (the request waits until the data is on the disk), and a slow dependency (a sleep or a slow upstream) that uses no CPU. You write a short diagnosis report per problem: symptom, evidence, cause, fix, and proof that the fix works.

This is the work of performance engineers at companies such as Netflix and Meta. Brendan Gregg's USE method and flame graphs are the standard approach, and eBPF is the base of tools such as Cilium, Pixie, Parca and Falco.

### Why this project is worth it
- You get a repeatable method instead of random tool use. The USE method gives a checklist that finds the bottleneck resource in minutes.
- You learn the difference between **on-CPU** and **off-CPU** time. A slow service with low CPU use is a common case, and a CPU flame graph cannot show it.
- You learn what eBPF is: small verified programs that run inside the kernel and send data to user space through maps and ring buffers. This knowledge now appears in observability, networking and security jobs.
- You learn to read kernel and runtime stacks, including the symbol problems (missing frame pointers, JIT code).
- The diagnosis reports are a strong portfolio artefact and good preparation for "a service is slow, what do you do?" interview questions.

### Suggested tech stack
- Ubuntu LTS (aarch64 or x86-64) in a VM — a kernel with BTF (`/sys/kernel/btf/vmlinux` exists) so that CO-RE programs work.
- A planted service in a language you know. Use a simple multi-threaded HTTP service (Java or Python) with endpoints for each problem. Java gives you JIT stack problems to learn. Pick one. The step 8 design needs a thread-per-request service (Java platform threads or Python threads). Do not use Go: goroutines move between OS threads, so the thread-ID key does not work.
- A load generator: `wrk`, `hey` or `oha`.
- Classic tools: `top`/`htop`, `vmstat`, `mpstat`, `iostat`, `pidstat` (package `sysstat`), `ss`, `strace` (use with care, it is slow).
- `perf` (package `linux-tools-*` on Ubuntu) and the FlameGraph scripts by Brendan Gregg (`stackcollapse-perf.pl`, `flamegraph.pl`), or `inferno` (Rust port).
- `bpftrace` — a high-level tracing language for one-liners and short scripts.
- BCC tools (package `bpfcc-tools`), for example `biolatency`, `offcputime`, `tcpretrans` — ready-made eBPF tools to compare with your own results. On Ubuntu, the package installs them with a `-bpfcc` suffix (`biolatency-bpfcc`, `offcputime-bpfcc`, `tcpretrans-bpfcc`).
- libbpf with libbpf-bootstrap (C), or Aya (Rust) — for the final tool.

### Expected outcomes
- A repository with the planted service, a load script, and one report per problem (symptom, USE table, evidence such as a flame graph, cause, fix, before/after numbers).
- At least two flame graphs: one on-CPU, one off-CPU.
- A file of `bpftrace` one-liners with notes on what each line shows.
- A small eBPF tool with source code, a build script, and a README. It prints a latency histogram per HTTP endpoint for the planted service.
- At the end you can explain: the USE method, how sampling profilers work (frequency, stack unwinding), what a flame graph axis means, the difference between on-CPU and off-CPU, what a kprobe, a tracepoint and a uprobe are, and why the eBPF verifier exists.

### Plan of actions
1. **[Mandatory]** Create the VM. Install `perf`, `bpftrace`, `bpfcc-tools`, `sysstat`, and a load generator. Check `uname -r`, `ls /sys/kernel/btf/vmlinux`, and `sudo bpftrace -e 'BEGIN { printf("ok\n"); exit(); }'`. — done when all three commands work.
2. **[Mandatory]** Build the planted service with four endpoints. Each endpoint has one hidden problem (CPU loop, lock contention, `fsync` per request, slow dependency with `sleep`). Add a load script for each. During the diagnosis, use only measurements, as if the code were unknown. — done when `wrk` shows poor latency on each endpoint.
3. **[Mandatory]** Apply the USE method. For CPU, memory, disk, network and (if relevant) file descriptors, record utilisation, saturation and errors from classic tools. Write a table per problem. — done when the table points to the busy resource for the CPU problem and the disk problem.
4. **[Mandatory]** Diagnose the CPU problem with `perf record -F 99 -g -p <pid> -- sleep 30`, then create a flame graph. Find the hot function, fix it, and measure again. For Python, start the service with `-X perf`. For Java, start the JVM with `-XX:+PreserveFramePointer` and run `jcmd <pid> Compiler.perfmap` before you read the stacks (see the symbols tip). — done when the flame graph shows the hot function and the fix gives lower latency in a `wrk` comparison.
5. **[Mandatory]** Diagnose the low-CPU problems. Show that the CPU is idle (`vmstat`, `pidstat -t`), then use off-CPU tracing (`offcputime` from BCC; on Ubuntu `offcputime-bpfcc`, or a `bpftrace` script on `sched:sched_switch`) to see where threads wait. Create an off-CPU flame graph. — done when you can name the lock or the sleep that causes the wait, with a stack as evidence.
6. **[Mandatory]** Diagnose the disk problem with `biolatency` (`biolatency-bpfcc` on Ubuntu) or `bpftrace` on block tracepoints (`tracepoint:block:block_rq_issue`, `tracepoint:block:block_rq_complete`), and `strace -c -f` for a short time. Show the `fsync` calls per request. Fix it (batching, or a documented durability trade-off). — done when the report shows `fsync` count and latency before and after.
7. **[Mandatory]** Write five `bpftrace` one-liners for your notes. For example: syscall count by process (`tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }`), `read` size histogram, files opened by process, TCP retransmits, and run-queue latency (this one needs a short script, for example `runqlat.bt` with the `sched_wakeup` and `sched_switch` tracepoints). Explain the output of each. — done when each one-liner runs on the VM and the notes explain what you see.
8. **[Mandatory]** Write one small eBPF tool with libbpf (C) or Aya (Rust). It measures the time from the request read to the response write of your service and prints a histogram per endpoint. See the tips for a simple design. This is the last and largest step (plan one to two weekends). You can prototype it first as a `bpftrace` script, then port it to libbpf or Aya. — done when the tool prints a separate histogram for at least two endpoints under load.
9. **[Optional]** Add a latency histogram metric to the service, and compare your tool with it. Explain the differences (clock, queueing, what each one measures).
10. **[Optional]** Measure the overhead of your eBPF tool and of `strace` on the service. Write down the throughput loss of each.

### Pitfalls and tips
- Measure first, change second. Change one thing at a time and repeat the same load. Without a repeatable load, you cannot prove that a fix works.
- A CPU flame graph shows only time spent on the CPU. A service that waits shows almost nothing. That is why the off-CPU step exists. Also check the USE table first: low CPU use plus high latency points to waiting.
- Stacks need symbols. Native code without frame pointers gives broken stacks with `-g`. Options are `--call-graph dwarf` (larger files), or rebuilding with frame pointers (`-fno-omit-frame-pointer`). For Java, start the JVM with `-XX:+PreserveFramePointer`. The JIT code also needs a symbol map: use `jcmd <pid> Compiler.perfmap` (JDK 17+) or `-XX:+DumpPerfMapAtExit`. The older `perf-map-agent` and async-profiler are alternatives. For Python 3.12+, start the service with `python -X perf` (or `PYTHONPERFSUPPORT=1`). CPython then writes `/tmp/perf-<pid>.map`, and `perf` and BCC tools show Python function names. This needs a CPython built with frame pointers (Ubuntu 24.04+ packages have them). Otherwise use `-X perf_jit` (3.13+) with `perf record --call-graph dwarf`. Without this, you see only interpreter frames such as `_PyEval_EvalFrameDefault`. Say which method you used in the report.
- Use `-F 99` or a similar odd frequency, and not 100. A frequency that is not a multiple of common timer rates avoids a bias with periodic work.
- The eBPF verifier rejects programs that can loop forever, read memory without a check, or use too much stack. Error messages are long. Read the last lines first. Keep the first version very small and add one feature at a time.
- Simple design for the per-endpoint tool. First run `strace -f -e trace=read,recvfrom,write,writev,sendto -p <pid>` under load, and see which syscalls the service really uses. Python's `http.server` usually reads with `recvfrom` and writes with `sendto`. Java uses `read` or `recv` for the request and `write` or `writev` for the response, depending on the JDK version.
  - Probes: use three probes, and filter all of them by the service PID (`bpf_get_current_pid_tgid() >> 32`). (1) At `sys_enter_<read>`, save the buffer pointer and the file descriptor in a map keyed by thread ID. (2) At `sys_exit_<read>`, read the first bytes from that buffer with `bpf_probe_read_user`. Continue only when the bytes start with an HTTP method (for example `GET `). Then get the path from `GET /path`, and store the path, the start timestamp and the file descriptor keyed by thread ID. (3) At `sys_enter_<write>`, look up the thread ID and continue only when `args->fd` is the same as the stored file descriptor. Then compute the latency, and add it to a histogram keyed by path. Delete the entry.
  - fd check: it is necessary because the service also reads and writes files on the same thread. For example, the disk endpoint writes its data file and calls `fsync` before it sends the response. Without the check, the timer stops at the file write and the histogram misses the `fsync` latency.
  - Runtime requirements: a Python service must use `ThreadingHTTPServer`. Plain `HTTPServer` handles one request at a time, so the lock-contention endpoint does not show contention. A Java service must run on platform threads: use `setExecutor(Executors.newFixedThreadPool(N))` on `HttpServer`. The default `HttpServer` executor has one thread, so the lock endpoint shows no contention. A virtual-thread server (java.md project 1) breaks the thread-ID key, because virtual threads move between OS threads.
  - Limits: this assumes one request at a time per thread and HTTP/1.1 without pipelining. Python `BaseHTTPRequestHandler` sends the headers and the body in separate `sendto` calls, so the end timestamp at the first write is approximate. Write these limits in your README. A uprobe on the handler function is an alternative.
- On Ubuntu, `perf` must match the running kernel version. If `perf` says the kernel version does not match, install the `linux-tools` package for `uname -r`. Also, `kernel.perf_event_paranoid` and `kernel.kptr_restrict` control what a non-root user sees. Run lab commands with `sudo`, only in your own VM.
- Tracing tools are powerful and they can slow a production system. `strace` can slow a process by a large factor. eBPF tools are much cheaper, but not free. Test overhead before use on a real server.

### Stretch goals
- Replace the polling parts of your tool with a ring buffer (`BPF_MAP_TYPE_RINGBUF`) and print events in user space.
- Add a second planted problem class: memory pressure, with a leak and swapping. Diagnose with `/proc/<pid>/smaps`, `vmstat` and a `bpftrace` allocation count.
- Use `bpftrace` to trace TCP connection latency and compare with the [packet-level debugging lab](networking.md#1-packet-level-debugging-lab).
- Look at how the same problems appear in containers. See [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) for cgroups limits, and build a CPU-throttling case with a cgroup v2 `cpu.max` limit.
- Connect the findings to service-level metrics in [OpenTelemetry observability stack with SLOs](kubernetes-platform.md#4-opentelemetry-observability-stack-with-slos).
