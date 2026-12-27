# Containers and sandboxing

You run containers every day, but you probably treat them as a black box. A container is not a lightweight virtual machine. It is a normal Linux process with a restricted view of the system (namespaces), a resource budget (cgroups), and a filtered set of system calls and privileges. In 2026 this knowledge matters more than before: teams run AI-generated and third-party code, and they must decide how strongly to isolate it. The four projects below go from "build a better image", through "understand images and runtimes by writing them", to "choose an isolation level for untrusted code".

Use your own machines only. Projects 3 and 4 need a Linux VM or a cheap VPS that you control. Do not run the untrusted-code tests from project 4 on a shared or company machine.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Production-grade container images](#1-production-grade-container-images) | S | ★☆☆ | multi-stage builds, minimal bases, non-root, `jlink`, BuildKit cache, CVE scanning |
| 2 | [OCI image puller and layer inspector](#2-oci-image-puller-and-layer-inspector) | M | ★★☆ | registry HTTP API, token auth, manifests, digests, tar layers, whiteouts |
| 3 | [Mini container runtime in Go](#3-mini-container-runtime-in-go) | L | ★★★ | namespaces, cgroups v2, `pivot_root`, overlayfs, veth and bridge |
| 4 | [Untrusted-code sandbox lab](#4-untrusted-code-sandbox-lab) | L | ★★★ | hardened containers, Landlock, gVisor, Firecracker, threat modeling, measurement |

Recommended order: 1, 2, 3, 4. Project 1 is independent and fast. Project 2 gives you a root filesystem that project 3 can use. Project 4 builds on the mental model from project 3, but you can start it after project 1.

---

## 1. Production-grade container images

**Size:** S (upper end: 2 days; if you are short of time, do only one scanner and skip step 6) · **Difficulty:** ★☆☆ · **Prerequisites:** You can write a basic `Dockerfile` and run `docker build` and `docker run`. A container engine on your Mac (Docker Desktop, OrbStack, Colima or Podman).

### Description
Take one Java 25 service and one Go service. Build each service as a naive image first (one stage, a full JDK or Go toolchain, runs as root). Then rebuild each as a small, non-root, scanned image. Compare image size, number of known vulnerabilities (CVEs), start time and build time, before and after.

Every company that runs containers has this problem. Large images are slow to pull, expose more packages to attackers, and produce long vulnerability reports. Platform teams enforce rules such as "non-root", "no shell in production" and "no critical CVEs".

### Why this project is worth it
- You learn what is really inside an image: a layer list, a base OS, a package database, your files. After this you read any `Dockerfile` critically.
- You learn the standard hardening steps once, with measurements: multi-stage builds, minimal or distroless bases, non-root users, and a smaller attack surface.
- You learn `jlink` for Java. A custom runtime image with only the modules you need is much smaller than a full JDK.
- You use a vulnerability scanner and learn to read its output. You also learn that "zero CVEs" depends on the scanner, the database date and the base image.
- The result is a reusable `Dockerfile` template for your work.

### Suggested tech stack
- Docker with BuildKit (the default builder in current Docker) or Podman/Buildah — build engine. Use whichever you have.
- A small Java 25 HTTP service and a small Go HTTP service — the two subjects. Use your own code or a trivial service with a `/health` endpoint.
- Base images: `eclipse-temurin` (JDK build stage), a small runtime base for Java, `gcr.io/distroless/static` with the `nonroot` tag for static Go binaries. The build stage and the Java runtime base must use the same libc (see the pitfalls). Check the registry for the exact current tags. Do not copy tags from old blog posts.
- `jdeps` and `jlink` (both in the JDK) — build a minimal Java runtime.
- Trivy and Grype — two vulnerability scanners. Using two shows that results differ.
- `dive` (optional) — shows the content of each layer.
- Syft (optional) — produces an SBOM (list of packages) for an image.

### Expected outcomes
- Two "before" images and two "after" images, with a table: size in MB, CVE count by severity for two scanners, cold start time, build time with an empty cache and with a warm cache.
- A Go image under about 20 MB and a Java image that is clearly smaller than the full-JDK image. (Exact numbers depend on your service. Report your own numbers.)
- Final images run as a non-root user, with no package manager in the Go image.
- At the end you can explain: how layers and the build cache work, why instruction order matters for cache hits, why a static Go binary can run on `scratch` or distroless, what `jlink` removes, and why a scanner finds fewer issues in a smaller image.

### Plan of actions
1. **[Mandatory]** Write the two services (or choose existing ones). Add `/health`. Build the naive `Dockerfile` for each (one stage, root user). Record image size with `docker image ls` and layer sizes with `docker history`. — done when both naive images run and the "before" numbers are in a table.
2. **[Mandatory]** Scan both naive images with Trivy and Grype. Record the CVE count by severity. Read five findings: find the package, the fixed version, and whether your code can reach it. — done when you can say which findings come from the base OS and which from your dependencies.
3. **[Mandatory]** Convert the Go image to a multi-stage build. Build with `CGO_ENABLED=0` and a static binary. Copy it into `gcr.io/distroless/static` and use the `nonroot` variant. — done when the image runs, `docker inspect --format '{{.Config.User}}'` shows a non-root user (distroless has no `id`; you can also use `docker top <container>` on the host), and there is no shell (`docker exec ... sh` fails).
4. **[Mandatory]** Convert the Java image to a multi-stage build. In the build stage run `jdeps` to find the needed modules, then `jlink` to create a runtime with `--strip-debug`, `--no-header-files`, `--no-man-pages` and compression (see `jlink --help`; on JDK 21 and newer the option is `--compress=zip-6` style). Copy the runtime into a small base image with the same libc as the build stage. The default `eclipse-temurin` JDK uses glibc, so use a glibc base such as `gcr.io/distroless/base-debian12` or `debian:*-slim`. For an Alpine (musl) runtime, build with an Alpine JDK image. — done when the app starts with the custom runtime and the image is much smaller than the JDK image.
5. **[Mandatory]** Add a non-root user to the Java image. Use a numeric UID in `USER` (for example `10001`), not a name. Make the application directory readable and not writable. Run with `--read-only` and a `tmpfs` for `/tmp`. — done when the container works with `--read-only --cap-drop ALL`.
6. **[Mandatory]** Add BuildKit cache mounts for dependency downloads (`RUN --mount=type=cache,target=...` for the Maven or Go module cache). Order instructions so that the dependency step is cached when only source code changes. — done when a rebuild after a one-line source change takes seconds, and you can show it in the build output.
7. **[Mandatory]** Scan the "after" images with both scanners. Fill in the final comparison table. Write five sentences: what changed, what did not change, what surprised you. — done when the table has before and after for size, CVE count, start time and build time.
8. **[Optional]** Check reproducibility. Build the same image twice and compare digests. Pass a fixed `SOURCE_DATE_EPOCH` and use BuildKit's timestamp rewrite option (`rewrite-timestamp` for the image exporter, in current BuildKit). Find what still differs. — done when you can list the sources of non-determinism in your build.
9. **[Optional]** Add a `.dockerignore` and a CI job that fails the build on high or critical findings. Add an SBOM with Syft.
10. **[Optional]** Try a Chainguard-style or other minimal base image and compare it with distroless.

### Pitfalls and tips
- Use `USER` with a numeric UID. Kubernetes `runAsNonRoot` cannot verify a user given by name, because it does not read `/etc/passwd` inside the image.
- A static Go binary needs `CGO_ENABLED=0`. With cgo enabled, the binary links to glibc, and it fails with a confusing "not found" error on `scratch` or distroless static.
- Match the libc of the build stage and the runtime base. A `jlink` runtime from a glibc JDK (the default `eclipse-temurin`) does not run on Alpine (musl). It fails with a confusing "not found" error. Use a glibc base, or build with `eclipse-temurin:<ver>-jdk-alpine` for an Alpine runtime. Do not use `gcr.io/distroless/java*` for a `jlink` runtime: it already contains a full JRE.
- Distroless images have no shell. You cannot `exec` into them to debug. Use a debug variant of the image for troubleshooting, or an ephemeral debug container in Kubernetes. Do not add a shell to the production image "just in case".
- Put the least-changing steps first. Copy `pom.xml` or `go.mod` and download dependencies before you copy the source. Any change in a layer invalidates all layers after it.
- Do not treat a low CVE count as proof of safety. A scanner reports only known issues in packages that it can identify. Also, the same image gives different results on different days, because the vulnerability database changes. Record the scan date.
- Never put secrets in `ARG`, `ENV` or `COPY`. They stay in the image layers and in `docker history`. Use `RUN --mount=type=secret`. Project 2 shows how easily a tool finds such secrets.
- The JVM reads the container memory limit. Set limits in the run command and test that the Java service starts with them. `jlink` removes modules your code may load by reflection. Test all endpoints, not only `/health`.

### Stretch goals
- Add a `HEALTHCHECK` or a Kubernetes probe and compare the start time of both images under a 256 MB memory limit.
- Build multi-architecture images (`linux/amd64` and `linux/arm64`) with `docker buildx`. Explain why this matters on Apple Silicon.
- Sign the image and verify the signature. See [Software supply-chain hardening](security.md#5-software-supply-chain-hardening).

---

## 2. OCI image puller and layer inspector

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** [Production-grade container images](#1-production-grade-container-images) (you know what an image and a layer are). Go or Rust basics. See [Go projects](go.md) or [Rust projects](rust.md) if you are new to both.

### Description
Write a command-line tool in Go or Rust. It talks directly to a container registry over HTTP, without Docker. The tool pulls an image by name (for example `alpine:3.20` or `ghcr.io/org/app:tag`), selects the right platform, downloads and verifies the layers, and unpacks them into a directory. It then prints a report: each layer with its compressed size, uncompressed size, the command that created it, and a list of files that look like secrets.

Real tools do this work: `skopeo`, `crane` and `oras` copy and inspect images, `dive` shows layers, and every container runtime and Kubernetes node pulls images this way. Security scanners such as Trivy unpack layers to find packages.

### Why this project is worth it
- You learn that an image is only JSON and tar files addressed by SHA-256 digests. After this, "image", "tag", "manifest", "index", "layer" and "digest" are precise terms for you.
- You learn the registry authentication flow (a `401` with a `WWW-Authenticate` header, then a token request). The same flow applies to every private registry you use at work.
- You learn how layers combine into a filesystem, including deleted files (whiteouts). This explains why deleting a file in a later `RUN` does not make the image smaller, and why a deleted secret is still in the image.
- You write a tar unpacker and learn path traversal attacks ("tar slip"). This is a common vulnerability class.
- The unpacked root filesystem is the input for project 3.

### Suggested tech stack
- Go (`net/http`, `archive/tar`, `compress/gzip`, `crypto/sha256`, `encoding/json`) or Rust (`reqwest`, `tar`, `flate2`, `sha2`, `serde`) — the standard tools in the ecosystem.
- Docker Hub (`registry-1.docker.io`) and GitHub Container Registry (`ghcr.io`) — public registries for anonymous pulls.
- A local registry (the open-source `registry` image, or `zot`) — for tests with no rate limit and no Internet.
- The OCI Image Specification and the OCI Distribution Specification — the reference. Read them, they are short.
- `crane manifest` and `skopeo inspect` — reference tools to compare your output.

### Expected outcomes
- A tool such as `imgpull alpine:3.20 --platform linux/arm64 --out ./rootfs` that produces a correct root filesystem.
- A command `imgpull inspect <image>` that prints the manifest digest, config digest, per-layer sizes and history.
- A secret finder that reports files such as `.env`, private keys and cloud credential files, with the layer where each file appears and the layer where it is deleted (if any).
- At the end you can explain: the difference between a tag and a digest, an image index and an image manifest, a layer digest and a `diff_id`, and how whiteout files work.

### Plan of actions
1. **[Mandatory]** Parse an image reference (`registry/repo:tag` and `repo@sha256:...`). Apply the Docker Hub defaults (`library/` prefix, `registry-1.docker.io`). — done when unit tests pass for at least eight reference forms.
2. **[Mandatory]** Implement the auth flow. Call `GET /v2/`. On `401`, read the `WWW-Authenticate: Bearer realm=...,service=...` header. Request an anonymous token with the right `scope` (`repository:<name>:pull`). Retry with `Authorization: Bearer ...`. — done when you can fetch a manifest from Docker Hub and from ghcr.io.
3. **[Mandatory]** Fetch the manifest for a tag. Send an `Accept` header with all four media types: OCI index, OCI manifest, Docker manifest list, Docker manifest v2. If you get an index, select the entry that matches `os` and `architecture`. Fetch that manifest by digest. — done when you print the config digest and layer digests for `linux/arm64` and `linux/amd64`.
4. **[Mandatory]** Download the config blob and the layer blobs from `/v2/<name>/blobs/<digest>`. Compute SHA-256 while you read. Compare with the digest and fail on a mismatch. — done when a deliberately corrupted download is rejected.
5. **[Mandatory]** Unpack the layers in order into a directory. Handle regular files, directories, symlinks and hard links. Apply whiteouts: a file `.wh.<name>` deletes `<name>`, and `.wh..wh..opq` makes a directory opaque. Reject any path that leaves the target directory. — done when your result for `alpine` matches `docker export` or `crane export` (compare file lists; `docker export` also adds `/.dockerenv`, `/etc/hosts`, `/etc/hostname` and `/etc/resolv.conf`, so expect these differences) and a tar-slip test archive is rejected.
6. **[Mandatory]** Print the layer report. Join the config `history` with the layers (history entries with `empty_layer: true` have no layer). Show the compressed size from the manifest and the uncompressed size from your unpacker. — done when the report for a multi-layer image lists the creating command for each layer.
7. **[Mandatory]** Add the secret finder. Scan each layer separately, not only the final filesystem. Match file names (`id_rsa`, `.env`, `.aws/credentials`) and a few content patterns (for example the `AKIA` prefix of AWS access key IDs and `-----BEGIN ... PRIVATE KEY-----`). — done when a test image that you build yourself with a secret added in one layer and deleted in the next layer is reported correctly.
8. **[Optional]** Support zstd layers (`application/vnd.oci.image.layer.v1.tar+zstd`) and credentials from `~/.docker/config.json` for private registries (use your own registry only).
9. **[Optional]** Cache blobs on disk by digest. Skip downloads that are present.
10. **[Optional]** Verify that each entry in `rootfs.diff_ids` in the config matches the SHA-256 of the matching uncompressed layer.

### Pitfalls and tips
- Registries often answer a blob request with a redirect to a CDN or object store. Do not forward the `Authorization` header to the new host. Some storage servers reject it, and you would send your token to a third party.
- There are two digests per layer. The manifest lists the digest of the compressed bytes. The config lists the `diff_id`, the digest of the uncompressed tar. Verify the compressed digest while downloading. Use the `diff_id` to verify the uncompressed content.
- A tag is a mutable name. A digest is an immutable content address. Production deployments should pin by digest. Print the digest of what you pulled.
- Tar slip: entry names such as `../../etc/passwd` or a symlink that points outside the target directory can write outside your output. Resolve and check every path before you write. Treat every image as untrusted input.
- Preserve file modes and symlinks, but do not apply device files (`mknod`) or setuid bits when you run as a normal user. Skip them with a warning.
- Anonymous pulls from Docker Hub have rate limits. Cache your downloads and use a local registry for development tests.
- Run the tool only against registries and images you are allowed to access.

### Stretch goals
- Add `imgpull push` for a simple image that you build in code (config, one layer, manifest). Test against a local registry.
- Implement a `diff` command between two images that lists files that differ per layer.
- Combine this project with project 3: run the unpacked root filesystem in your own runtime.

---

## 3. Mini container runtime in Go

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Go basics ([Go projects](go.md)). Linux command-line skills ([Bash and Linux](bash-linux.md)). Project 2 is optional. **A Linux VM is required** (Lima, OrbStack, UTM or Multipass on your Mac, or a VPS). Namespaces and cgroups do not exist on macOS.

### Description
Build a small container runtime called `mini`. The command `mini run --mem 64m --pids 50 ./rootfs /bin/sh` starts a process in new namespaces. The process sees its own hostname, its own process tree (PID 1), its own mounts with a different root directory, and its own network interface with an IP address and Internet access through a bridge. cgroups v2 limit its memory and its number of processes. An overlay filesystem keeps the root filesystem image unchanged.

This is what `runc` does under Docker, containerd, CRI-O and Kubernetes. The talk "Containers from scratch" by Liz Rice shows the first part. You extend it with cgroups, overlayfs and networking.

### Why this project is worth it
- You see that a container is a process. After this you debug container problems (permission denied, OOM kill, no network, "why is PID 1 ignoring SIGTERM") from first principles.
- You learn the Linux building blocks that all container tools share: `clone` flags, `unshare`, `setns`, `pivot_root`, mount propagation, cgroups, `veth`, bridges and NAT.
- You learn why Docker, Podman, Kubernetes and sandbox tools such as gVisor and Firecracker exist and what each of them replaces.
- You do hard systems programming in Go with `syscall` and `golang.org/x/sys/unix`. This skill transfers to security, platform and SRE roles.

### Suggested tech stack
- Go and `golang.org/x/sys/unix` — raw syscalls. `os/exec` with `SysProcAttr` sets clone flags.
- A Linux VM with a recent kernel (5.x or 6.x) and cgroups v2 (the default on current distributions). Run as root for the MVP.
- An Alpine "minirootfs" tarball, or the output of project 2 — a small root filesystem to run.
- The `ip` command (iproute2) and `nftables` — first for manual network setup, then replaced by code.
- `github.com/vishvananda/netlink` (optional) — Go library to create veth pairs and bridges.
- The man pages `namespaces(7)`, `cgroups(7)`, `pivot_root(2)`, `mount(2)`, `veth(4)` — the primary reference.

### Expected outcomes
- A runnable `mini run` command with hostname, PID, mount and network isolation, and with resource limits.
- Demonstrations that prove each feature: `ps` shows PID 1, `hostname` differs from the host, a memory hog gets OOM-killed at the limit, a fork bomb stops at the pids limit, a ping to a public IP works from inside the container.
- A document with one diagram that shows all kernel objects that `mini run` creates, and the cleanup order.
- At the end you can explain: what each namespace type isolates, why a mount namespace plus `pivot_root` is not the same as `chroot`, how cgroups v2 limits are written to files, and how a veth pair connects a container to a bridge.

### Plan of actions
1. **[Mandatory]** Prepare the Linux VM and a root filesystem directory (extract Alpine minirootfs, with the architecture of your VM). Run `unshare` and `chroot` by hand in the shell to feel the behavior. — done when you run `/bin/sh` from the rootfs with a separate hostname.
2. **[Mandatory]** Write `mini run` in Go with the re-exec pattern. The parent starts `/proc/self/exe child ...` with `SysProcAttr.Cloneflags` set to `CLONE_NEWUTS | CLONE_NEWPID | CLONE_NEWNS`. The child sets the hostname and runs the command. — done when `hostname` differs and the process sees itself as PID 1.
3. **[Mandatory]** In the child: make mounts private (`mount("", "/", "", MS_REC|MS_PRIVATE, "")`). Bind-mount the rootfs on itself. Call `pivot_root`. Unmount the old root. Mount `/proc`, and `tmpfs` on `/tmp` and `/dev` (add minimal `/dev/null`, `/dev/zero`, `/dev/urandom` as bind mounts from the host). — done when `ls /` shows only the rootfs and `ps` works, and the host `/home` is not reachable.
4. **[Mandatory]** Add cgroups v2. Create `/sys/fs/cgroup/mini-<id>`. Write limits to `memory.max`, `pids.max` and `cpu.max`. Write the child PID to `cgroup.procs` before it runs the command. Remove the cgroup on exit. If the VM has swap, set `memory.swap.max` to `0` for the test, or the hog can swap instead of being OOM-killed. Tip: with the re-exec pattern the child starts at once. Synchronize parent and child with a pipe (the child waits until the parent has set up the cgroup), or use `SysProcAttr.UseCgroupFD` and `CgroupFD` (Go 1.20 and newer) to start the child directly in the cgroup. — done when a `tail /dev/zero`-style memory hog is killed at the limit (check `memory.events`) and a fork loop stops at the pids limit.
5. **[Mandatory]** Add overlayfs. Mount `lowerdir=<rootfs>,upperdir=<run>/upper,workdir=<run>/work` as the container root. Delete the run directory on exit. — done when a file written in the container is not in the original rootfs, and two containers from the same rootfs do not see each other's changes.
6. **[Mandatory]** Add `CLONE_NEWNET`. Create a bridge `mini0` on the host with an IP. For each container create a veth pair, move one end into the container namespace, set its IP and a default route, and enable `ip_forward` and NAT (masquerade) with nftables. Do the first version with `ip` commands called from Go. The parent must move the veth end into the namespace before the child runs the command, so use the same pipe synchronization as in step 4. — done when `ping 1.1.1.1` and a DNS lookup work inside the container (copy a working `resolv.conf` into the rootfs).
7. **[Mandatory]** Write a cleanup routine and a test script. Cleanup runs on normal exit and on `SIGINT` and `SIGTERM`. The script starts and stops 20 containers in a loop and checks that no mounts, cgroups, veth devices or processes remain. — done when the host has no leftovers after the loop.
8. **[Optional]** Add `CLONE_NEWUSER` with UID and GID mappings, so that root in the container is an unprivileged user on the host. This is how rootless containers work. It needs extra care for mounts and cgroups.
9. **[Optional]** Drop capabilities and add a seccomp filter (for example with `libseccomp-golang`). Check what changes for the process.
10. **[Optional]** Replace the `ip` commands with netlink calls. Add `-p host:container` port publishing.

### Pitfalls and tips
- Go runtime threads and namespaces do not mix well. A Go program has many OS threads, and some namespace calls (`unshare`, `setns`) act only on the calling thread. This is why runtimes re-exec themselves: the child process is created already inside the new namespaces, and its first code is single-threaded setup before the command starts.
- Mount propagation surprises everybody. On systemd hosts `/` is `shared` by default, so mounts in your new mount namespace may leak to the host. Make the mount tree private first. If you skip this, you can end up with stray mounts on the host.
- `pivot_root` needs the new root to be a mount point. This is the reason for the bind mount of the rootfs onto itself. After `pivot_root`, unmount the old root, or the container can still reach the host filesystem. This is the difference from a plain `chroot`, which a root process can escape.
- cgroups v2 has the "no internal processes" rule: a cgroup that has children with controllers enabled cannot hold processes. Enable the controllers in the parent `cgroup.subtree_control`, and put processes only in leaf cgroups. Test on a clean VM first, because a systemd-managed cgroup tree can already use some controllers.
- If Docker is also installed in the VM, its iptables rules can set the `FORWARD` policy to `DROP`, and traffic from `mini0` fails. Use a VM without Docker for this project, or add an explicit accept rule for `mini0`.
- Run in a VM that you can destroy. A bug in cleanup code leaves mounts and network devices. A mount error with `rm -rf` on a rootfs that is still bind-mounted can delete real files. Unmount first, check with `findmnt`, then delete.
- PID 1 in a PID namespace ignores signals that have no handler. This explains why `docker stop` sometimes waits 10 seconds. Use an init process, or install signal handlers in your child.
- This is an educational runtime. Do not use it to run untrusted code. Real runtimes handle many more attack paths. Project 4 covers the isolation gap.

### Stretch goals
- Follow the OCI runtime specification: read a `config.json` and run a bundle. Compare your behavior with `runc` using the same bundle.
- Add `mini exec` that joins the namespaces of a running container with `setns`.
- Add a checkpoint of the state in a JSON file, and commands `mini ps` and `mini stop`.

---

## 4. Untrusted-code sandbox lab

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** [Production-grade container images](#1-production-grade-container-images). Project 3 is strongly recommended, because you need its model of namespaces, cgroups and capabilities. Go or Rust basics (for the Landlock wrapper in step 5). A Linux VM (or VPS) that you own. Firecracker needs KVM (see the pitfalls).

### Description
Modern software runs code that nobody reviewed: AI-generated code from a coding agent, user-submitted code in an online judge, customer plugins, CI jobs from pull requests. You build a lab that runs the same set of untrusted test programs under four increasing levels of isolation, and you compare them. The levels are: (1) a hardened Docker container, (2) a process restricted with Landlock, (3) a container run by gVisor, (4) a Firecracker microVM. You measure start-up time and overhead. You write a threat model that states what each level stops, and what it does not stop.

This problem exists in industry now. Cloud providers use Firecracker (AWS Lambda and Fargate) and gVisor (GKE Sandbox, and Cloud Run in its first-generation execution environment; the second generation uses a microVM). AI agent platforms use sandboxes for code execution. If you build an agent, see [Prompt-injection lab](ai-mcp-automation.md#6-prompt-injection-lab-attack-and-defend-an-agent), which needs this kind of isolation for its code-execution tool.

**Safety and legal note:** Run this lab only on your own VM or VPS. Use only the harmless test programs below (resource abuse, file reads, network calls to your own lab hosts). Do not look for or run real kernel or runtime exploits. Do not scan or attack external hosts. The goal is to compare isolation designs, not to break out.

### Why this project is worth it
- You learn to choose isolation by threat model, not by habit. The key question is: which shared component does an attacker need to compromise? For a container it is the host Linux kernel. For gVisor it is a user-space kernel plus a small host interface. For a microVM it is the hypervisor and the device model.
- You learn the hardening options of a normal container and see how much they already stop.
- You get real numbers for the trade-off between security, start time and performance.
- You write a threat model document, a skill that interviews and design reviews ask for. The document is a portfolio item.

### Suggested tech stack
- A Linux VM or VPS with a recent kernel. Landlock needs kernel 5.13 or newer. Check with `cat /sys/kernel/security/lsm` that `landlock` is active.
- Docker or Podman — level 1. Use the flags `--network none`, `--read-only`, `--cap-drop ALL`, `--security-opt no-new-privileges`, `--pids-limit`, `--memory`, `--cpus`, `--user`, and a `tmpfs` for scratch space. The engine applies its default seccomp profile. You can also try a stricter custom profile.
- Landlock — level 2. Use a small wrapper in Go (`github.com/landlock-lsm/go-landlock`) or Rust (`landlock` crate) that restricts filesystem access (and network access on a kernel that supports it, ABI v4 or newer) and then runs the program. Landlock restricts a process that is already running. It is not a container.
- gVisor (`runsc`) as a Docker runtime — level 3. It works with `--runtime=runsc` after you register it. It implements the Linux system call interface in user space.
- Firecracker — level 4. A microVM monitor that needs `/dev/kvm`. You need an uncompressed guest kernel, an ext4 root filesystem (the output of project 2 or 1, converted), and a JSON configuration or API calls over a Unix socket. Communicate with the guest through vsock or the serial console.
- Test programs in Python (and one in Go) — the "untrusted code".
- `hyperfine` or a simple Bash loop with `date +%s%N` — timing. `sysbench` or a CPU and file I/O test of your own — overhead.

### Expected outcomes
- A set of at least eight "attack-like" test programs and a runner script. Each program has an expected result per isolation level.
- A results matrix (program by level) with `blocked`, `limited` or `allowed`, with evidence (the error message, the exit code, the log line).
- A measurement table: cold start time (median of 20 runs), a CPU benchmark, a file I/O benchmark, and a system-call-heavy benchmark. Run each level under the same limits.
- A threat model document (two to four pages): assets, attacker, trust boundaries, what each level stops, residual risks, and a recommendation for two scenarios (an AI coding agent on a developer laptop, and a multi-tenant online code runner).
- At the end you can explain: the difference between a shared-kernel container, a user-space kernel and a hardware-virtualized VM, why seccomp and capabilities reduce but do not remove kernel exposure, and why start time and I/O performance get worse as isolation increases.

### Plan of actions
1. **[Mandatory]** Prepare the lab VM. Install the container engine. Check kernel features (Landlock, cgroups v2, KVM if available). Write down the kernel version and the CPU. — done when `docker run --rm alpine true` works and you have a file with the lab facts.
2. **[Mandatory]** Write the threat model draft first. List the attacker (code you did not write), the assets (host files, secrets in environment variables, the cloud metadata address, other tenants, CPU and memory), and the goals (read secrets, reach the network, exhaust resources, persist, escape). — done when the document has a table of attacker goals.
3. **[Mandatory]** Write the test programs. Each program is small and harmless. Examples: (a) allocate memory until it fails; (b) start processes in a loop, with a hard cap built into the test so your VM survives; (c) read `/etc/shadow` and a canary file that you placed in the host home directory; (d) connect to a local lab server and to the metadata address `169.254.169.254`; (e) write a large file to the disk; (f) call `mount`, `ptrace` and `unshare` and print the errors; (g) a busy loop for a CPU limit test; (h) read environment variables for a fake secret. — done when each program runs on the bare VM and prints a clear result.
4. **[Mandatory]** Level 1: run all programs in a hardened Docker container with the flags listed above. Write down which programs are blocked and by which control (network none, read-only root, cgroup limits, capability drop, seccomp). Then remove one flag at a time and see which test changes. — done when you can map each blocked test to one control.
5. **[Mandatory]** Level 2: write the Landlock wrapper. Allow reading a small directory with the program and its libraries, and writing only to one scratch directory. Add resource limits with `setrlimit` or a cgroup, because Landlock does not limit CPU or memory. — done when the canary file read fails with a permission error and the scratch write works.
6. **[Mandatory]** Level 3: install gVisor, register `runsc` as a Docker runtime, and run the same programs with the same flags. Record the differences, for example the `dmesg` output and the failed system calls that gVisor does not implement. — done when all programs run and the matrix has a gVisor column.
7. **[Mandatory]** Measure. For levels 0 (plain process, as the baseline), 1, 2 and 3 run the start-time test (20 runs) and the three benchmarks. Use the same CPU and memory limits. Report the median and the spread. — done when the table is complete and you can explain the biggest difference.
8. **[Optional]** Level 4: run the programs inside a Firecracker microVM. This needs KVM. On a laptop VM, nested virtualization is available only on some Apple Silicon setups (newer chips with a recent macOS and a VM tool that supports it). A cheap VPS may not offer KVM at all. Use a provider that offers nested virtualization or bare metal, and check `ls /dev/kvm` first. — done when the programs run in the guest, the matrix has a fourth column, and you have a start-time number.
9. **[Mandatory]** Finish the threat model. Add the results matrix and the measurements. Write the recommendation for the two scenarios, and state what you would add (egress proxy, short-lived credentials, per-run fresh sandbox, log and alert). — done when a colleague can decide from the document which level to use.
10. **[Optional]** Compare with a WebAssembly sandbox. See [WebAssembly plugin host with Wasmtime](rust.md#4-webassembly-plugin-host-with-wasmtime). Add it as another column for the programs that you can compile to WASM.

### Pitfalls and tips
- Containers share the host kernel. Every allowed system call is attack surface in that kernel. Capability dropping, seccomp and read-only mounts reduce the surface and the damage, but a kernel bug can still break the boundary. This is the reason to move to gVisor or a microVM for hostile code.
- Do not mount the Docker socket (`/var/run/docker.sock`) or use `--privileged` in the sandbox. Both give the code control over the host. Search your own `docker run` commands for them.
- "Network none" is the strongest and simplest network control. If the code needs the network, use a proxy that allows only listed hosts, and block the cloud metadata address. A sandbox with open egress can send your data out, even if it cannot read host files.
- Isolation does not protect data that you put inside the sandbox. Do not pass real credentials, API keys or tokens as environment variables. Use short-lived, narrow credentials, and assume that the code can read everything inside.
- Measure start time honestly. Separate "first start" (image pull and cache warm-up) from "warm start". Use the median of many runs. A single run is noise.
- gVisor does not implement every system call and has a higher cost for system-call-heavy and I/O-heavy work. Compare the results on your own workloads. Treat any number from another blog as a hint, not a fact.
- Firecracker gives the strongest boundary here, but it needs more work: a kernel, a root filesystem, a network device setup and a way to run commands in the guest. Keep it as the optional last level. A lab with three levels and a good threat model is better than four levels and no analysis.
- Put resource limits on the lab VM too, and take a snapshot before you start. A fork test without a hard cap can freeze the VM.

### Stretch goals
- Build a small "run this code" service that picks the isolation level by a policy, and uses a fresh sandbox for each request.
- Add pre-warmed sandboxes (a pool) and measure how much it reduces the start time.
- Add Kubernetes `RuntimeClass` with gVisor on a local cluster. See [Kubernetes platform projects](kubernetes-platform.md).

---

## Next projects

- [Software supply-chain hardening](security.md#5-software-supply-chain-hardening) — sign and verify the images from project 1.
- [Prompt-injection lab](ai-mcp-automation.md#6-prompt-injection-lab-attack-and-defend-an-agent) — use the sandbox from project 4 for the code-execution tool of an agent.
- [WebAssembly plugin host with Wasmtime](rust.md#4-webassembly-plugin-host-with-wasmtime) — another way to isolate untrusted code.
- [Kubernetes platform projects](kubernetes-platform.md) — run your hardened images with a restricted pod security context.
