# Suricata — Operator Cheatsheet (IDS / IPS / NSM)

> **AUTHORIZATION / LEGAL**
> These techniques are for networks and systems you **own** or are **explicitly authorized** to monitor and test. Running IDS/IPS on traffic you do not control, or inline-blocking on production paths without change approval, can be illegal and/or cause outages. Get written scope. Unauthorized interception/monitoring of traffic is a crime in most jurisdictions.

**Verified versions (Aug 2026):** stable `8.0.6` (main) and `7.0.17` (LTS), both released 2026-07-13. `8.0` is the correct default for new builds (runtime plugins, JA4, more parsers moved to Rust). `7.0` is the conservative LTS line. [UNCERTAIN] 7.0 LTS support window — commonly cited as into 2027–2028; confirm on the OISF roadmap before committing to it.

Scope of this sheet: Linux (Ubuntu/Debian/RHEL) standalone + Docker. Substitute `ens33`/`eth0` with your real NIC everywhere.

---

## Phase 0 — Install

### Ubuntu (OISF PPA — preferred for latest stable)
```bash
# main/stable branch (8.0.x)
sudo add-apt-repository -y ppa:oisf/suricata-stable
sudo apt-get update && sudo apt-get install -y suricata jq
# pin to LTS branch instead of stable:
# sudo add-apt-repository -y ppa:oisf/suricata-7.0
# confirm build + capture features compiled in
suricata -V
suricata --build-info | grep -E 'AF_PACKET|NFQ|PF_RING|Rust|HTTP2|features'
```

### Debian (repo is usually stale — use backports)
```bash
# see what the base repo offers first
apt-cache policy suricata
# pull a newer build from backports (adjust codename)
sudo apt-get install -y -t bookworm-backports suricata
```

### RHEL / Rocky / Alma (COPR)
```bash
# enable OISF COPR, then install
sudo dnf install -y epel-release dnf-plugins-core
sudo dnf copr enable -y @oisf/suricata-8.0
sudo dnf install -y suricata jq
```

### Source build (when you need a specific version / custom features)
```bash
# deps (Debian/Ubuntu family)
sudo apt-get install -y build-essential libpcre2-dev libyaml-dev \
  libjansson-dev libcap-ng-dev libmagic-dev libnetfilter-queue-dev \
  libnss3-dev pkg-config rustc cargo make
# fetch + verify signature (never skip the .sig check on a security tool)
curl -LO https://www.openinfosecfoundation.org/download/suricata-8.0.6.tar.gz
curl -LO https://www.openinfosecfoundation.org/download/suricata-8.0.6.tar.gz.sig
# import OISF key then verify (key id from suricata.io/download)
gpg --verify suricata-8.0.6.tar.gz.sig suricata-8.0.6.tar.gz
tar xf suricata-8.0.6.tar.gz && cd suricata-8.0.6
# --enable-nfqueue is required for inline IPS via NFQUEUE
./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
  --enable-nfqueue --enable-lua
make -j"$(nproc)"
# install-full = binaries + default config + ET Open ruleset in one shot
sudo make install-full
sudo ldconfig
```

> `make install-conf` = config only; `make install-rules` = config + latest ET ruleset; `make install-full` = both. Plain `make install` gives you a binary with no config — you'll then wonder why it won't start.

### Docker (`jasonish/suricata` — community image, well maintained)
```bash
# seed a host config dir from the image defaults, then edit on the host
mkdir -p ./etc ./logs ./lib
docker run --rm -it -v "$(pwd)/etc:/etc/suricata" jasonish/suricata:latest -V
# IDS run: host net + the caps Suricata actually needs
docker run -d --name suricata --network host \
  --cap-add=NET_ADMIN --cap-add=NET_RAW --cap-add=SYS_NICE \
  -v "$(pwd)/etc:/etc/suricata" \
  -v "$(pwd)/logs:/var/log/suricata" \
  -v "$(pwd)/lib:/var/lib/suricata" \
  jasonish/suricata:latest -i eth0
```
```yaml
# docker-compose.yml — pin the tag in production, don't ride :latest
services:
  suricata:
    image: jasonish/suricata:8.0.6      # pin, don't use :latest in prod
    container_name: suricata
    network_mode: host                   # required to see host NICs
    cap_add: [NET_ADMIN, NET_RAW, SYS_NICE]
    environment:
      SURICATA_OPTIONS: "-i eth0 -vvv"
      PUID: "1000"
      PGID: "1000"
    volumes:
      - ./etc:/etc/suricata
      - ./logs:/var/log/suricata
      - ./lib:/var/lib/suricata
    restart: unless-stopped
```
```bash
# run suricata-update / suricatasc INSIDE the container
docker exec suricata suricata-update
docker exec suricata suricatasc -c reload-rules
```

> Docker limits: `--network host` is effectively mandatory for live capture (bridge networking only sees NAT'd container traffic). NFQUEUE-based IPS inside containers is painful (no nf_queue in many kernels/WSL/linuxkit) — prefer **AF_PACKET inline** for containerized IPS. Image tags trail upstream releases by a short window; `:latest` currently tracks the 8.0.x line but pin an explicit tag so a silent bump can't change detection behavior under you. [UNCERTAIN] exact tag lag at time of reading — check the Docker Hub tag list.

---

## Phase 1 — Interface & pre-flight

```bash
# find the NIC that actually carries traffic (rarely eth0 on modern Ubuntu)
ip -br addr
ip route get 1.1.1.1          # dev on the internet path
# for a passive SPAN/TAP sensor, pick the mirror NIC (usually has NO IP)
```
```bash
# CRITICAL: disable NIC offload or the kernel hands Suricata reassembled/
# oversized frames and you get truncated payloads + missed detections
sudo ethtool -K ens33 gro off lro off tso off gso off
# make it persistent (systemd unit / networkd / rc.local) — ethtool changes
# do NOT survive reboot on their own
ethtool -k ens33 | grep -E 'generic-receive|large-receive|tcp-segmentation'
```

---

## Phase 2 — Configuration (`/etc/suricata/suricata.yaml`)

```bash
# set HOME_NET to YOUR address space; everything else is EXTERNAL_NET.
# wrong HOME_NET = alerts fire in the wrong direction or not at all.
sudoedit /etc/suricata/suricata.yaml
```
```yaml
# vars — the single most impactful config block
vars:
  address-groups:
    HOME_NET: "[192.168.0.0/16,10.0.0.0/8,172.16.0.0/12]"
    EXTERNAL_NET: "!$HOME_NET"
```
```yaml
# capture: AF_PACKET is the default/right choice on Linux.
# threads:auto pins one thread per RSS queue; cluster_flow keeps a flow on
# one thread (correct for stateful detection).
af-packet:
  - interface: ens33
    threads: auto
    cluster-id: 99
    cluster-type: cluster_flow
    defrag: yes
    use-mmap: yes
    tpacket-v3: yes
```
```yaml
# outputs: EVE JSON is the machine-readable feed everything downstream eats.
outputs:
  - eve-log:
      enabled: yes
      filetype: regular
      filename: eve.json
      types:
        - alert:
            metadata: yes
            tagged-packets: yes
        - anomaly
        - http
        - dns
        - tls
        - flow
        - stats
```
```bash
# apply-safely: ALWAYS validate before restart (see Phase 4)
sudo suricata -T -c /etc/suricata/suricata.yaml -v
```

---

## Phase 3 — Rules (`suricata-update`)

```bash
# default run pulls ET Open into /var/lib/suricata/rules/suricata.rules
sudo suricata-update
# discover + enable additional sources
sudo suricata-update update-sources
sudo suricata-update list-sources
sudo suricata-update enable-source et/open
sudo suricata-update enable-source oisf/trafficid
sudo suricata-update list-enabled-sources
```
```bash
# targeted control without hand-editing rule files:
# disable.conf / enable.conf / modify.conf / drop.conf live in /etc/suricata/
echo 're:heartbleed'            | sudo tee -a /etc/suricata/disable.conf   # kill noisy sigs by regex/sid
echo '2010935'                  | sudo tee -a /etc/suricata/drop.conf      # convert alert->drop (IPS)
# re-run to apply the .conf changes
sudo suricata-update
```
```bash
# point Suricata at the merged file (suricata.yaml)
#   default-rule-path: /var/lib/suricata/rules
#   rule-files: [suricata.rules]
# offline test that a ruleset even loads, no capture:
suricata -T -S /var/lib/suricata/rules/suricata.rules -l /tmp
```

> Local/private rules: keep hand-written sigs in their own file (e.g. `local.rules`) and add via `suricata-update --local /etc/suricata/local.rules` so an update can't clobber them.

---

## Phase 4 — Validate before you run

```bash
# full dry-run: parses yaml + loads all rules, runs nothing. Non-zero exit = broken.
sudo suricata -T -c /etc/suricata/suricata.yaml -v
# offline detection sanity check against a known-bad pcap
suricata -r /path/to/sample.pcap -l /tmp/out -k none
jq -c 'select(.event_type=="alert") | .alert.signature' /tmp/out/eve.json | sort | uniq -c
```

---

## Phase 5 — Run modes

```bash
# IDS (passive) — AF_PACKET, foreground, verbose (Ctrl-C to stop)
sudo suricata -c /etc/suricata/suricata.yaml -i ens33 -vvv
# as a service
sudo systemctl enable --now suricata
sudo systemctl status suricata
```
```bash
# offline pcap analysis (forensics / rule dev). -k none skips checksum checks
# on already-captured traffic (offloaded captures show bad checksums).
suricata -r capture.pcap -l ./out -k none
# recurse a directory of pcaps
suricata -r ./pcaps/ --pcap-file-recursive -l ./out
```
```bash
# IPS via NFQUEUE (inline, blocks). Traffic must be steered to the queue first.
# 1) steer FORWARD traffic (routing/bridge host) into queue 0:
sudo iptables -I FORWARD -j NFQUEUE --queue-num 0 --queue-bypass
#    --queue-bypass = fail-open if Suricata dies; drop it for fail-closed.
# 2) run Suricata bound to that queue:
sudo suricata -c /etc/suricata/suricata.yaml -q 0
```
```yaml
# IPS via AF_PACKET inline (no NFQUEUE; two NICs bridged copy-mode).
# preferred for containers/kernels without nf_queue.
af-packet:
  - interface: eth0
    copy-mode: ips
    copy-iface: eth1
  - interface: eth1
    copy-mode: ips
    copy-iface: eth0
```

> IPS reality check: `alert` rules never block — only `drop`/`reject` actions do, and only when Suricata runs inline (`-q` or AF_PACKET IPS). A drop rule in pure IDS mode does nothing. Validate blocking on a lab path before touching production routing.

---

## Phase 6 — Runtime control (unix socket)

```bash
# live rule reload WITHOUT dropping traffic or restarting
sudo suricatasc -c reload-rules
# non-blocking variant (returns immediately, reload happens async)
sudo suricatasc -c ruleset-reload-nonblocking
# interactive shell
sudo suricatasc
#   suricatasc> iface-stat ens33      # per-iface drop counters
#   suricatasc> capture-mode
#   suricatasc> uptime
# feed a pcap into a running unix-socket-mode instance
sudo suricatasc -c "pcap-file /data/x.pcap /tmp/out"
```
[UNCERTAIN] exact command name across versions — if `reload-rules` is rejected, run `suricatasc` interactively and use `command-list` to enumerate what your build supports.

---

## Phase 7 — Output & triage (`/var/log/suricata/`)

```bash
# the four files you actually read:
#   eve.json   -> structured everything (JSON per line)
#   fast.log   -> one-line human alerts
#   stats.log  -> engine counters (drops, memcap)
#   suricata.log-> engine startup/errors
```
```bash
# alerts only, flattened to the fields that matter
jq -c 'select(.event_type=="alert")
       | {ts:.timestamp, sig:.alert.signature, cat:.alert.category,
          sev:.alert.severity, src:.src_ip, sp:.src_port,
          dst:.dest_ip, dp:.dest_port, proto:.proto}' \
  /var/log/suricata/eve.json
```
```bash
# top firing signatures (tuning target list)
jq -r 'select(.event_type=="alert") | .alert.signature' \
  /var/log/suricata/eve.json | sort | uniq -c | sort -rn | head -20
# talkers by dest for a given signature
jq -r 'select(.alert.signature | test("ET MALWARE")) | .dest_ip' \
  /var/log/suricata/eve.json | sort | uniq -c | sort -rn
# live tail of alerts only
tail -f /var/log/suricata/eve.json | jq -c 'select(.event_type=="alert") | .alert.signature'
```
```bash
# pull extracted TLS SNI / JA4 / HTTP host for hunting
jq -r 'select(.event_type=="tls") | .tls.sni'        /var/log/suricata/eve.json | sort -u
jq -r 'select(.event_type=="http")| .http.hostname'  /var/log/suricata/eve.json | sort -u
```

---

## Phase 8 — Performance tuning

```bash
# are you DROPPING packets? this is the number that matters.
grep -E 'capture.kernel_drops|kernel_packets' /var/log/suricata/stats.log | tail
# via socket:
sudo suricatasc -c iface-stat ens33
```
```yaml
# levers, in order of impact:
# 1. threads: auto + RSS queues matched to CPU
# 2. cluster-type: cluster_flow (correctness) vs cluster_qm (needs NIC RSS symmetry)
# 3. ring-size: raise if kernel_drops climb under burst
af-packet:
  - interface: ens33
    threads: auto
    cluster-type: cluster_flow
    ring-size: 200000
```
```yaml
# memcaps: raise when you see 'memcap' counters incrementing (dropped reassembly)
stream:
  memcap: 4gb
  reassembly:
    memcap: 8gb
    depth: 1mb          # NOTE: default 1mb limits some DCERPC visibility; tune per CVE guidance
```
```bash
# pin worker threads / isolate CPUs for high pps sensors
# (set threading.set-cpu-affinity: yes in yaml, then define cpu-affinity sets)
```

> Rule of thumb: if `kernel_drops` > ~0.1% you are blind to that fraction of traffic. Fix drops (offload, ring-size, threads, memcap) before you trust any "no alerts" conclusion.

---

## Phase 9 — Writing custom rules

```text
# anatomy: action proto src dir dst (options; sid; rev;)
# sid ranges: 1000000-1999999 is reserved for LOCAL rules — use it.
alert http $HOME_NET any -> $EXTERNAL_NET any ( \
  msg:"LOCAL exfil - suspicious UA"; flow:established,to_server; \
  http.user_agent; content:"evil-agent"; nocase; \
  classtype:trojan-activity; sid:1000001; rev:1;)
```
```text
# DNS query match
alert dns $HOME_NET any -> any any ( \
  msg:"LOCAL DNS lookup to known-bad domain"; \
  dns.query; content:"bad.example.com"; nocase; \
  sid:1000002; rev:1;)
```
```text
# TLS SNI / JA4 (8.x) — fingerprint-based detection
alert tls any any -> any any ( \
  msg:"LOCAL JA4 match"; ja4.hash; content:"t13d1516h2_..."; \
  sid:1000003; rev:1;)
```
```bash
# validate + hot-load a single local rule file
suricata -T -S /etc/suricata/local.rules -l /tmp
sudo suricatasc -c reload-rules
```

> PCRE is expensive: anchor with a fast `content:` match before `pcre:` or you tank throughput. Always add `flow:established` to skip scan noise. Every rule needs a unique `sid` and a bumped `rev` on edit or reloads silently keep the old one.

---

## Phase 10 — When it fails, do this

```bash
# "sees zero traffic"  -> wrong interface OR offload mangling frames
ip route get 1.1.1.1; sudo ethtool -K ens33 gro off lro off tso off gso off
# "won't start"        -> config/rule parse error
sudo suricata -T -c /etc/suricata/suricata.yaml -v; tail -50 /var/log/suricata/suricata.log
# "no alerts ever"     -> HOME_NET wrong, or rules not loaded, or all drops
jq -r 'select(.event_type=="stats") | .stats.detect.alert' /var/log/suricata/eve.json | tail
grep -c '' /var/log/suricata/rules/suricata.rules      # did rules actually load?
# "checksum errors on pcap" -> offloaded capture; add -k none
suricata -r cap.pcap -k none -l ./out
# "IPS drop rule doesn't block" -> you're in IDS mode; need -q / AF_PACKET inline
# "high kernel_drops"  -> Phase 8: offload, ring-size, threads, memcap
```

---

## Reporting & remediation angle

```text
# Finding template (what a report row should carry):
#   - Signature + SID + category + severity
#   - src/dst/ports/proto + timestamp (UTC) + flow_id (pivot key)
#   - Evidence: eve.json record, extracted SNI/host/JA4, pcap slice
#   - Disposition: TP / FP / benign-true-positive
# Remediation by finding class:
#   scan/recon      -> ingress ACL, rate-limit, confirm exposure is intended
#   malware C2       -> block dst (FW/DNS sinkhole), isolate host, IR handoff
#   policy (cleartext creds, EOL TLS) -> enforce encryption, deprecate protocol
#   exploit attempt  -> patch target CVE, add drop rule inline, verify not successful
# FP reduction: tune via disable.conf/modify.conf + suricata-update, not by
# deleting vendor rule files (updates restore them).
```

---

## Tool-to-phase map

```text
Phase                     Primary tool / command
------------------------- ----------------------------------------
Install                   apt/dnf + OISF PPA/COPR | docker jasonish/suricata
Interface / pre-flight    ip, ethtool
Configure                 suricata.yaml (vars, af-packet, eve-log)
Rules                     suricata-update (+ disable/enable/drop.conf)
Validate                  suricata -T ; suricata -r <pcap>
Run (IDS)                 suricata -i <if> | systemctl
Run (IPS)                 iptables NFQUEUE + suricata -q 0 | AF_PACKET inline
Runtime control           suricatasc (reload-rules, iface-stat)
Output / triage           jq over eve.json ; fast.log ; stats.log
Performance               stats.log kernel_drops ; af-packet threads/ring-size
Rule authoring            local.rules (sid 1000000+) ; suricata -T -S
```

## Quick index (most-used)

```bash
suricata -V                                   # version
suricata --build-info                         # compiled features/capture methods
suricata -T -c /etc/suricata/suricata.yaml -v # validate config+rules, run nothing
suricata -i ens33 -vvv                        # IDS on interface
suricata -r cap.pcap -k none -l ./out         # offline pcap analysis
suricata -q 0                                 # IPS via NFQUEUE 0
sudo suricata-update                          # fetch/merge rules
suricata-update list-sources                  # available rule feeds
sudo suricatasc -c reload-rules               # hot rule reload
sudo suricatasc -c iface-stat ens33           # live drop counters
jq -c 'select(.event_type=="alert")' /var/log/suricata/eve.json   # alerts
grep kernel_drops /var/log/suricata/stats.log # are we dropping packets?
ethtool -K ens33 gro off lro off tso off gso off  # kill offload before capture
```
