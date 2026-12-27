# Suricata EVE JSON → SIEM (Elastic & Splunk) — Operator Cheatsheet

> **AUTHORIZATION / LEGAL**
> For infrastructure you own or are authorized to operate. EVE logs carry full payload metadata (URLs, SNI, credentials in cleartext protocols, base64 packets) — treat the pipeline as sensitive data in transit and at rest. Encrypt shipping, restrict index access, and honor data-retention/PII policy.

Companion sheet. Scope: getting Suricata's `eve.json` into **Elastic Stack** and **Splunk** the way it's done in production — starting with **source-side volume control** (the thing that actually sinks these deployments), then shipping, parsing, correlation, and detection. Versions Aug 2026: Suricata `8.0.6`/`7.0.17`, Elastic `9.3.x` / `8.19.x`, Splunk 9.x.

---

## Phase 0 — Source-side volume control (do this FIRST)

EVE at full verbosity is huge — flow/http/tls/dns dominate. A busy sensor emits **tens–hundreds of GB/day**; unfiltered ingest blows your Elastic disk or Splunk license. Cut at the source, not downstream.

```yaml
# suricata.yaml — split outputs: a LEAN alert feed to the SIEM, a FULL local feed
# for retention/forensics. Two eve-log blocks, different filenames.
outputs:
  - eve-log:
      enabled: yes
      filename: eve-alerts.json          # -> ship THIS to the SIEM
      types:
        - alert:
            metadata: yes
            tagged-packets: no            # payload packets are heavy; keep off for SIEM
        - anomaly: { enabled: yes }
  - eve-log:
      enabled: yes
      filename: eve-full.json            # -> keep local, rotate hard, don't ship
      types: [http, dns, tls, flow, files, smb, ssh]
```
```yaml
# community-id: ON. It's the join key that correlates Suricata flows with Zeek,
# firewall, and endpoint logs in the SIEM. Non-negotiable for real correlation.
outputs:
  - eve-log:
      community-id: yes
      community-id-seed: 0
```
```yaml
# trim the biggest offenders when you DO ship protocol logs:
#   - flow: drop or sample (highest volume, lowest per-event value)
#   - http: cap logged headers; don't log bodies
#   - drop 'stats' from the shipped feed (keep locally for tuning)
# per-type conditional logging (8.x): only log tls with a JA3/SNI, etc.
```
```bash
# hard log rotation so a full disk can't kill the sensor (logrotate, not Suricata reopen alone)
cat >/etc/logrotate.d/suricata <<'EOF'
/var/log/suricata/*.json /var/log/suricata/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    nocreate
    sharedscripts
    postrotate
        /usr/bin/suricatasc -c reopen-log-files >/dev/null 2>&1 || true
    endscript
}
EOF
```

> Rule of thumb: ship `alert` + `anomaly` to the SIEM for detection; keep `flow`/`http`/`dns`/`tls` in a local, short-retention full feed for pivoting during IR. If you must centralize protocol logs, sample `flow` and drop packet captures first.

---

## Phase 1 — Elastic: shipping paths

Two supported paths. **Elastic Agent integration is the current recommendation**; the Filebeat module still works but Elastic steers new deployments to Agent/Fleet.

### Path A — Elastic Agent + Suricata integration (recommended, Stack ≥ 8.11)
```text
# Fleet UI: Integrations -> Suricata -> Add. Point the input at the EVE file:
#   Paths: /var/log/suricata/eve-alerts.json
# Agent handles multiline JSON, ECS mapping, ingest pipeline, dashboards, data streams.
# Data lands in: logs-suricata.eve-*   (ECS fields: source.ip, destination.ip,
#   suricata.eve.alert.signature, network.community_id, etc.)
```

### Path B — Filebeat module (legacy but fine, esp. air-gapped/no-Fleet)
```bash
sudo filebeat modules enable suricata
```
```yaml
# /etc/filebeat/modules.d/suricata.yml
- module: suricata
  eve:
    enabled: true
    var.paths: ["/var/log/suricata/eve-alerts.json"]
```
```bash
# one-time: load index template, ingest pipeline, dashboards
sudo filebeat setup --pipelines --modules suricata
sudo filebeat setup --dashboards
sudo systemctl restart filebeat
# verify the ingest pipeline exists (parsing lives server-side in ES):
curl -s localhost:9200/_ingest/pipeline/filebeat-*-suricata-* | jq 'keys'
```

### Path C — Logstash (when you need custom enrichment/routing)
```ruby
# /etc/logstash/conf.d/suricata.conf
input { file { path => "/var/log/suricata/eve-alerts.json"
               codec => json sincedb_path => "/var/lib/logstash/sincedb_suricata" } }
filter {
  if [event_type] == "alert" {
    # enrich: GeoIP on external side, tag internal assets, drop noisy sids
    geoip { source => "src_ip" target => "src_geo" }
    if [alert][signature_id] in [2100498, 2013504] { drop {} }   # source-of-truth FP list
  }
}
output { elasticsearch { hosts => ["https://es:9200"]
                         data_stream => "true"
                         ssl_enabled => true } }
```

> Field model: the Agent integration and Filebeat module both map to **ECS** (`source.ip`, `destination.port`, `network.protocol`, `network.community_id`, `tls.*`, `dns.*`) and stash the raw event under `suricata.eve.*`. Write detections against ECS fields, not the raw ones, so they survive schema changes.

---

## Phase 2 — Splunk: shipping paths

### Path A — Universal Forwarder monitoring the file (standard on-host)
```ini
# UF inputs.conf on the sensor
[monitor:///var/log/suricata/eve-alerts.json]
disabled = false
index = suricata
sourcetype = suricata:eve        # if using Splunk_TA_suricata; else 'suricata' / '_json'
# huge active file? make dedup robust across rotation:
crcSalt = <SOURCE>
```
```bash
# THE #1 UF FAILURE: permissions. Suricata writes eve.json 0640 root:root; the UF
# runs as a non-root user and silently can't read it. Fix with a group + acl:
sudo usermod -aG suricata splunkfwd
sudo chmod 640 /var/log/suricata/eve-alerts.json
# or set log file perms in suricata.yaml logging, or run UF with read access via ACL:
sudo setfacl -m u:splunkfwd:r /var/log/suricata/eve-alerts.json
```
```bash
# diagnose ingestion on the UF (in this order):
/opt/splunkforwarder/bin/splunk btool inputs list --debug | grep -A5 suricata
/opt/splunkforwarder/bin/splunk list inputstatus       # file position vs size = lag
tail -f /opt/splunkforwarder/var/log/splunk/splunkd.log | grep -i eve
```

### Path B — HEC via syslog-ng/Splunk Connect for Syslog (appliances, containers, pfSense)
```text
# when you can't run a UF (appliance/container), send EVE to Splunk HEC.
# HEC endpoint: https://<splunk>:8088/services/collector/event ; token auth.
# syslog-ng -> HEC (SC4S is this, packaged). Route by event_type to sourcetypes.
# DO NOT point Splunk indexers directly at a syslog UDP port — use a dedicated
# syslog receiver (SC4S) then HEC. Direct syslog ingest loses events under load.
```
```bash
# quick HEC smoke test
curl -k https://splunk:8088/services/collector/event \
  -H "Authorization: Splunk <HEC_TOKEN>" \
  -d '{"event":{"event_type":"alert","test":1},"sourcetype":"suricata:eve","index":"suricata"}'
```

### Parsing / CIM
```text
# Splunk_TA_suricata (jwindley) or TA-suricata (jorritfolmer) give CIM-compliant
# field extractions + sourcetypes: suricata:alert, suricata:dns, suricata:tls, ...
# Install the TA on: indexers/HF (parsing) AND search heads / ES (knowledge objects).
# Without a TA, Splunk still auto-KVs the JSON, but you lose CIM (Network_Traffic,
# Intrusion_Detection data models) that ES correlation searches depend on.
```
```ini
# volume control at the forwarder: nullQueue everything except alerts if you only
# want detections indexed (props/transforms on the HF or UF that parses):
# props.conf
[suricata:eve]
TRANSFORMS-drop = drop_non_alert
# transforms.conf
[drop_non_alert]
REGEX = "event_type":"(?!alert|anomaly)
DEST_KEY = queue
FORMAT = nullQueue
```

> CIM mapping is the payoff: with the TA, Suricata alerts populate the **Intrusion_Detection** data model and flows populate **Network_Traffic**, so Enterprise Security correlation searches and the Network dashboards light up automatically. Skipping the TA works for ad-hoc search but breaks ES content.

---

## Phase 3 — Correlation keys & enrichment

```text
# pivot keys, in order of usefulness:
#   community_id  -> cross-tool flow join (Suricata <-> Zeek <-> firewall <-> EDR)
#   flow_id       -> ties all EVE events of ONE flow together (alert+http+tls+files)
#   ja3 / ja3s / ja4 -> client/server TLS fingerprint hunting across encrypted traffic
#   tls.sni / http.hostname / dns.rrname -> domain-based pivots
# Example: from one alert, pull the whole flow story:
```
```bash
# jq at the source (fast triage before it even reaches the SIEM)
FLOW=$(jq -r 'select(.event_type=="alert")|.flow_id' eve-full.json | head -1)
jq -c --argjson f "$FLOW" 'select(.flow_id==$f)|{t:.timestamp,et:.event_type,
  sni:.tls.sni,host:.http.hostname,q:.dns.rrname}' eve-full.json
```

---

## Phase 4 — Detection & hunting queries

### Splunk (SPL)
```text
# top firing signatures by category (tuning + threat overview)
index=suricata event_type=alert
| stats count by alert.signature alert.category
| sort - count
```
```text
# beaconing hunt: many connections, few bytes, regular cadence to one dest
index=suricata event_type=flow
| stats count avg(flow.bytes_toserver) as avgb dc(dest_port) as ports by src_ip dest_ip
| where count>50 AND avgb<500 AND ports<3
```
```text
# rare JA3 across the estate (possible malware TLS)
index=suricata event_type=tls tls.ja3.hash=*
| stats dc(src_ip) as clients count by tls.ja3.hash
| where clients<=2
```

### Elastic (KQL / ES|QL)
```text
# KQL in Kibana Security / Discover
event.kind:"alert" and suricata.eve.alert.severity<=2 and not destination.ip:10.0.0.0/8
```
```sql
-- ES|QL: top external talkers triggering high-severity alerts
FROM logs-suricata.eve-*
| WHERE suricata.eve.event_type == "alert" AND suricata.eve.alert.severity <= 2
| STATS hits = COUNT(*) BY source.ip, suricata.eve.alert.signature
| SORT hits DESC
| LIMIT 25
```

> Detection hygiene: alert on `alert.severity <= 2` and specific categories (trojan-activity, exploit, cnc) first; treat `flow`/protocol logs as hunting/enrichment surface, not alert sources. Build correlation on `community_id` so a Suricata alert auto-joins EDR/firewall context.

---

## Phase 5 — Pipeline reliability (what breaks in prod)

```text
# symptom -> cause -> fix
# no events, other logs fine  -> UF/agent can't READ eve.json (perms) -> group/ACL (Phase 2)
# events lag then stop        -> ingest slower than write / rotation race -> rotate harder,
#                                raise pipeline throughput, split alert vs full feeds
# duplicate events            -> file rotation w/o crcSalt / re-read on truncate -> crcSalt=<SOURCE>
# license/disk blowout        -> shipping flow/http/tls unfiltered -> Phase 0 source-side cut
# parsed as one blob / no KV  -> multiline not handled / no TA -> Agent module or TA handles JSON
# fields missing in ES/CIM    -> TA/integration only on wrong tier -> install on parsing + SH tiers
# gaps under burst            -> direct syslog UDP to indexer -> use SC4S/HEC, never raw UDP ingest
```
```bash
# is the sensor even keeping up (drops upstream make the SIEM lie about "quiet")?
grep -E 'capture.kernel_drops' /var/log/suricata/stats.log | tail
# if Suricata is dropping packets, missing alerts are a SENSOR problem, not a pipeline one.
```

> The most common false conclusion: "the SIEM shows no alerts, so the network is clean." Verify (1) the sensor isn't dropping packets, (2) the shipper is reading the current file, and (3) the file position is tracking the file size. Only then trust the silence.

---

## Tool-to-phase map

```text
Phase                     Elastic                         Splunk
------------------------- ------------------------------- ------------------------------
Volume control (source)   suricata.yaml split eve outputs + logrotate (same for both)
Ship                      Elastic Agent integration       Universal Forwarder monitor
  (alt)                   Filebeat module / Logstash      HEC via SC4S/syslog-ng
Parse                     ECS ingest pipeline (auto)      Splunk_TA_suricata (CIM)
Correlate                 network.community_id, flow_id   community_id, flow_id
Detect                    KQL / ES|QL, Elastic Security   SPL, Enterprise Security DMs
Debug                     agent/filebeat logs, pipeline   btool, list inputstatus, splunkd.log
```

## Quick index

```bash
# --- source-side (both SIEMs) ---
# split alert vs full eve outputs + community-id in suricata.yaml (Phase 0)
suricatasc -c reopen-log-files                 # after logrotate

# --- Elastic ---
sudo filebeat modules enable suricata
sudo filebeat setup --pipelines --modules suricata
curl -s localhost:9200/_ingest/pipeline/'*suricata*' | jq 'keys'

# --- Splunk ---
setfacl -m u:splunkfwd:r /var/log/suricata/eve-alerts.json   # fix the #1 perms bug
splunk list inputstatus                        # file position vs size = ingest lag
# HEC smoke test:
curl -k https://splunk:8088/services/collector/event -H "Authorization: Splunk <TOKEN>" \
  -d '{"event":{"event_type":"alert"},"sourcetype":"suricata:eve","index":"suricata"}'

# --- correlation ---
# join a whole flow story by flow_id (jq at source) — see Phase 3
```
