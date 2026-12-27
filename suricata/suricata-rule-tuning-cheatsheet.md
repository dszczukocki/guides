# Suricata — Rule Management & Tuning (Operator Cheatsheet)

> **AUTHORIZATION / LEGAL**
> For sensors you own or are explicitly authorized to operate. Converting rules to `drop` on a production path is a change-controlled action — a bad suppression or drop rule can blind you to a real intrusion or break legitimate traffic. Stage every ruleset in IDS mode before you inline-block.

Companion to the Suricata install/usage sheet. Scope: `suricata-update` mechanics, thresholding/suppression, datasets & IP reputation at IOC scale, rule profiling, and the false-positive workflow a SOC actually runs. Versions as of Aug 2026: Suricata `8.0.6` / `7.0.17`, `suricata-update 1.3.x`.

---

## Phase 1 — `suricata-update` mechanics (beyond the happy path)

```bash
# where things live (know these cold):
#   /etc/suricata/update.yaml            -> update config (sources, custom feeds)
#   /etc/suricata/{enable,disable,drop,modify}.conf -> tuning inputs
#   /var/lib/suricata/rules/suricata.rules -> the SINGLE merged output file
#   /var/lib/suricata/update/            -> cache + source index
```
```bash
# refresh the source index, then browse/enable feeds
sudo suricata-update update-sources
sudo suricata-update list-sources                      # all known feeds
sudo suricata-update list-sources --free               # only no-registration feeds
sudo suricata-update enable-source et/open
sudo suricata-update enable-source oisf/trafficid
sudo suricata-update enable-source et/pro secret-code=<API_CODE>   # paid ET Pro
sudo suricata-update list-enabled-sources
```
```bash
# the run itself: fetch -> apply enable/disable/modify/drop -> merge -> write
sudo suricata-update
# after update, hot-reload WITHOUT restart (no packet loss):
sudo suricatasc -c reload-rules
```

> `suricata-update` merges *everything* into one `suricata.rules`. Do not hand-edit that file — it's overwritten every run. All persistent tuning goes in the `.conf` files or `update.yaml`.

### Air-gapped / offline update (real prod, no internet on the sensor)
```bash
# on an internet-connected staging box: fetch, don't merge, tarball the cache
sudo suricata-update --no-merge -o ./ruleset-staging
tar czf ruleset-$(date +%F).tgz -C ./ruleset-staging .
# transfer to sensor, then point update at a local file:// or fetched dir
sudo suricata-update --no-test \
  --local /srv/rules/local.rules \
  --disable-conf /etc/suricata/disable.conf \
  --data-dir /var/lib/suricata
```
```bash
# custom / internal feed over http(s) or file (add to update.yaml sources:)
#   sources:
#     - https://intel.internal/rules/company.rules.tar.gz
# or one-shot without editing config:
sudo suricata-update --url https://intel.internal/rules/company.rules.tar.gz
```

---

## Phase 2 — Targeted enable / disable / modify / drop

```bash
# disable.conf — kill noisy or irrelevant sigs (matched by sid, group, regex, or metadata)
cat >> /etc/suricata/disable.conf <<'EOF'
# by SID
2100498
# by regex on msg
re:heartbleed
# by whole group file
group:emerging-icmp.rules
# by metadata tag (e.g. drop policy-only noise)
metadata: policy balanced-ips drop
EOF
```
```bash
# enable.conf — force-enable rules a feed ships disabled by default
cat >> /etc/suricata/enable.conf <<'EOF'
re:MALWARE
2019401
EOF
```
```bash
# modify.conf — rewrite rules in place (format: <id-selector> "<from>" "<to>")
# real use: flip an alert to drop, or raise a threshold, without forking the feed
cat >> /etc/suricata/modify.conf <<'EOF'
# convert a specific sig to drop
2019401 "alert" "drop"
# widen a rule's port with a regex substitution
re:ET\ EXPLOIT "flow:established,to_server;" "flow:established,to_server; threshold: type limit, track by_src, count 1, seconds 60;"
EOF
```
```bash
# drop.conf — bulk convert alert->drop for IPS by selector (simpler than modify)
cat >> /etc/suricata/drop.conf <<'EOF'
re:ET\ CNC
group:emerging-malware.rules
EOF
# apply all four:
sudo suricata-update && sudo suricatasc -c reload-rules
```

> Precedence gotcha: a rule disabled in `disable.conf` won't be re-enabled by a broad `enable.conf` regex unless the enable selector is at least as specific. When a rule "won't turn on," check both files.

---

## Phase 3 — Thresholding & suppression (`threshold.config`)

The FP workhorse. Lives at `/etc/suricata/threshold.config`. Applied at load; reload to take effect. Four directive types:

```text
# suppress — silence a sig entirely or for specific hosts (best FP tool)
# gen_id is almost always 1 for text rules.
suppress gen_id 1, sig_id 2019401
suppress gen_id 1, sig_id 2019401, track by_src, ip 10.20.0.0/24
suppress gen_id 1, sig_id 2013504, track by_either, ip 192.0.2.10
```
```text
# threshold — control HOW OFTEN a sig fires
#   type limit     -> at most N alerts per window (dedupe a flood)
#   type threshold -> only alert AFTER N hits per window (catch brute-force)
#   type both      -> N hits AND then rate-limited
threshold gen_id 1, sig_id 2001219, type both,      track by_src, count 5, seconds 60
threshold gen_id 1, sig_id 2100498, type limit,     track by_dst, count 1, seconds 300
threshold gen_id 1, sig_id 2002087, type threshold, track by_src, count 20, seconds 60
```
```text
# rate_filter — auto-change a rule's ACTION under load (e.g. escalate to drop
# only when a scan crosses a rate). Powerful for adaptive IPS.
rate_filter gen_id 1, sig_id 2001219, track by_src, count 10, seconds 30, \
  new_action drop, timeout 120
```
```text
# event_filter — global default thresholding for ALL rules (rarely; blunt)
event_filter gen_id 1, sig_id 0, type limit, track by_src, count 1, seconds 60
```
```bash
# in-rule alternative (per-rule, versioned with the rule): detection_filter
#   detection_filter: track by_src, count 10, seconds 60;
# use this in your OWN rules; use threshold.config to tune VENDOR rules you can't edit.
```

> `track by_src` vs `by_dst` matters: for inbound scan/brute-force track `by_src` (the attacker); for a noisy server-side sig track `by_dst`. `by_rule` counts globally and will hide distributed activity — avoid it for security-relevant sigs.

---

## Phase 4 — Datasets & IP reputation (IOC matching at scale)

Hand-writing 50k `content` rules is wrong. Use `dataset`/`datarep` and `iprep`.

```text
# dataset — match a value (md5, sha256, domain, ja3, string) against a big set,
# and optionally LEARN new values live. One rule, millions of IOCs.
alert dns any any -> any any (msg:"IOC domain hit"; \
  dns.query; to_sha256; \
  dataset:isset, baddomains, type sha256, load /var/lib/suricata/datasets/baddomains.lst; \
  sid:1000100; rev:1;)
```
```text
# state-building dataset (track seen values across flows; e.g. first-seen JA3)
alert tls any any -> any any (msg:"new JA3 observed"; \
  ja3.hash; dataset:set, seen_ja3, type string, state /var/lib/suricata/datasets/seen_ja3.lst; \
  sid:1000101; rev:1;)
```
```bash
# manage datasets live over the unix socket (add/remove IOCs w/o reload)
sudo suricatasc -c "dataset-add baddomains sha256 <base64_or_hex_value>"
sudo suricatasc -c "dataset-remove baddomains sha256 <value>"
# dump current members
sudo suricatasc -c "dataset-dump"
```
```text
# datarep — dataset WITH a reputation score (threshold on score in-rule)
alert ip any any -> any any (msg:"high-rep bad IP"; \
  iprep:any,BadHosts,>,80; sid:1000102; rev:1;)
```
```bash
# iprep setup (categories + reputation files) in suricata.yaml:
#   reputation-categories-file: /etc/suricata/iprep/categories.txt
#   default-reputation-path: /etc/suricata/iprep
#   reputation-files: [reputation.list]
# categories.txt:  1,BadHosts,Known bad hosts
# reputation.list: 1.2.3.4,1,90   (ip,category,score 0-127)
```

> Datasets are the correct answer to "ingest a TI feed of 200k indicators." Refresh the `.lst` files out-of-band and `reload-rules`, or push single IOCs via `suricatasc` for real-time blocklisting. `state` datasets persist learned values; `load` datasets are read-only.

---

## Phase 5 — Rule profiling & performance

```bash
# static analysis: which rules are expensive / mis-written, WITHOUT running traffic
sudo suricata --engine-analysis -c /etc/suricata/suricata.yaml -S /var/lib/suricata/rules/suricata.rules
#   -> /var/log/suricata/rules_analysis.txt  (flags rules w/ no fast_pattern, slow pcre, etc.)
```
```bash
# fast_pattern check: every content rule needs a good fast_pattern or it scans every packet.
# grep for rules likely missing one (short/ambiguous content):
grep -L 'fast_pattern' /var/lib/suricata/rules/suricata.rules   # (per-file heuristic)
```
```text
# force a better fast_pattern in your own rules when the auto-pick is weak:
content:"|00 01|"; content:"X-Evil-Header"; fast_pattern; nocase; http.header;
```
```bash
# runtime rule profiling (needs a --enable-profiling build; adds overhead)
#   in yaml: profiling: rules: enabled: yes
# after a run:
sort -t, -k... /var/log/suricata/rule_perf.log   # top ticks/checks per sid
# live engine counters (drops, memcap, rule matches) without profiling build:
sudo suricatasc -c dump-counters | jq '.message.detect'
```
```bash
# find the rules actually loaded / count by group
grep -c '^alert\|^drop' /var/lib/suricata/rules/suricata.rules
suricata -T -c /etc/suricata/suricata.yaml -v 2>&1 | grep -Ei 'rules? loaded|failed'
```

> Perf triage order: (1) kill rules with no/weak `fast_pattern`, (2) anchor `pcre` behind a `content` prefilter, (3) add `flow:established` to skip scan noise, (4) scope `$HOME_NET`/`$EXTERNAL_NET` tightly so rules don't evaluate on irrelevant directions. A single un-anchored `pcre` on a high-traffic protocol can dominate CPU.

---

## Phase 6 — False-positive workflow (the SOC loop)

```text
# 1. IDENTIFY the noisy sid from the SIEM / eve.json
jq -r 'select(.event_type=="alert") | .alert.signature_id' eve.json \
  | sort | uniq -c | sort -rn | head
```
```text
# 2. DECIDE disposition:
#    benign true positive (real but expected)  -> suppress by src/dst subnet
#    outright false positive (bad rule)         -> disable.conf
#    noisy but useful                           -> threshold (limit/both)
#    real & should block                        -> modify to drop / drop.conf (IPS)
# 3. ENCODE it in the right file (never edit suricata.rules):
#    suppress/threshold -> threshold.config
#    disable/enable/modify/drop -> the .conf + rerun suricata-update
# 4. APPLY + VERIFY:
sudo suricata-update && sudo suricatasc -c reload-rules
#    confirm the sid stopped / rate dropped in the SIEM over the next window.
```

> Tuning discipline: change ONE thing, reload, observe a full traffic cycle, then move on. Batch changes make it impossible to attribute a regression. Keep `threshold.config`, `disable.conf`, etc. in version control — they are your detection posture.

---

## Phase 7 — Config files you tune around rules

```text
# classification.config — maps classtype -> priority (drives alert.severity)
# reference.config     — maps reference keywords (cve, url) to base URLs
# these ship with the ruleset; align classtype priorities with YOUR triage SLAs
grep -R 'config classification' /etc/suricata/classification.config | head
```

---

## Phase 8 — Scheduling & safe rollout

```bash
# systemd timer to update + reload nightly with a validation gate
cat >/etc/systemd/system/suricata-update.service <<'EOF'
[Unit]
Description=Update Suricata rules
[Service]
Type=oneshot
# --no-reload: we validate first, then reload only if the config tests clean
ExecStart=/usr/bin/suricata-update --no-reload
ExecStartPost=/usr/bin/suricata -T -c /etc/suricata/suricata.yaml
ExecStartPost=/usr/bin/suricatasc -c reload-rules
EOF
cat >/etc/systemd/system/suricata-update.timer <<'EOF'
[Unit]
Description=Nightly Suricata rule update
[Timer]
OnCalendar=*-*-* 03:30:00
RandomizedDelaySec=1800
Persistent=true
[Install]
WantedBy=timers.target
EOF
sudo systemctl enable --now suricata-update.timer
```

> Never `reload-rules` blindly in cron. Gate on `suricata -T` so a broken feed can't take detection offline. In IPS, stage new rulesets as `alert` first, watch for FPs a cycle, then promote to `drop` via `drop.conf`.

---

## Tool-to-phase map

```text
Task                         Command / file
---------------------------- --------------------------------------------
Manage feeds                 suricata-update {update-sources,list-sources,enable-source}
Merge + apply tuning         suricata-update  (reads *.conf + update.yaml)
Silence FP                   threshold.config: suppress
Rate-limit noisy sig         threshold.config: threshold type limit/both
Adaptive block               threshold.config: rate_filter new_action drop
Disable/enable/modify/drop   disable.conf / enable.conf / modify.conf / drop.conf
IOC matching at scale        dataset / datarep + suricatasc dataset-add
IP reputation                iprep + categories.txt + reputation.list
Static rule audit            suricata --engine-analysis -> rules_analysis.txt
Runtime hot-spots            suricatasc dump-counters | rule_perf.log
Safe rollout                 suricata -T gate + suricatasc reload-rules
```

## Quick index

```bash
sudo suricata-update update-sources                       # refresh feed index
sudo suricata-update enable-source et/open                # enable a feed
sudo suricata-update                                      # fetch+merge+apply .conf
sudo suricatasc -c reload-rules                           # hot reload, no drops
echo '2019401' | sudo tee -a /etc/suricata/disable.conf   # kill a sig
echo '2019401 "alert" "drop"' >> /etc/suricata/modify.conf # alert->drop
# threshold.config:
#   suppress gen_id 1, sig_id N, track by_src, ip CIDR    # silence FP for hosts
#   threshold gen_id 1, sig_id N, type both, track by_src, count 5, seconds 60
#   rate_filter gen_id 1, sig_id N, track by_src, count 10, seconds 30, new_action drop, timeout 120
sudo suricatasc -c "dataset-add baddomains sha256 <val>"  # live IOC add
sudo suricata --engine-analysis -S rules/suricata.rules   # static rule audit
sudo suricatasc -c dump-counters | jq '.message.detect'   # live match/drop counters
```
