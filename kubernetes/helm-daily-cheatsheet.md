> **AUTHORIZATION / LEGAL** — These commands install, upgrade, and delete workloads on clusters you **own or are explicitly authorized to operate**. `helm upgrade --install` mutates state; `--force-replace` can delete/recreate resources; installing third-party charts runs code and templates you may not have audited. Render and review (`helm template` / `--dry-run`) before applying. Unauthorized changes to systems you don't control are illegal.

# Helm Daily Cheatsheet (Operator Grade)

Facts current as of **2026-08-30**. Latest: **Helm 4.1.3**; Helm 4.0.0 GA **2025-11-12**. Helm 3: last limited feature release **2026-09-09**, security support ends **2027-02-10** — migrate now.

**Helm 4 drift you must know (bites daily):**
```text
Server-side apply       : DEFAULT for NEW installs. Migrated Helm 3 releases LATCH to client-side
                          until you pass --server-side explicitly. Expect mixed behavior in a fleet.
--force        -> --force-replace          (old flag warns, still works)
--atomic       -> --rollback-on-failure    (old flag warns, still works)
--post-renderer: now takes a PLUGIN NAME, not an executable path
registry login : DOMAIN ONLY (helm registry login ghcr.io), not a full URL
Plugins        : WASM runtime (CLI/getter/post-renderer types); legacy plugins still work
Charts         : apiVersion v2 charts run unchanged. Chart v3 = "coming soon", not in 4.0/4.1
Migration      : in-place binary swap. NO 2to3-style step; release storage format is identical
```

---

## 0. Setup — repos, registries, plugins

```bash
# classic chart repos
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update                          # refresh ALL repo indexes before searching/installing
helm repo list

# OCI registries (the modern default) — login is DOMAIN-ONLY in Helm 4
helm registry login ghcr.io -u <user>     # NOT https://ghcr.io/...  <- rejected in v4
helm pull oci://ghcr.io/org/charts/api --version 2.1.0
```

```bash
# search
helm search repo <term> --versions        # all chart versions, not just latest
helm search hub <term>                     # Artifact Hub (15k+ charts)
```

---

## 1. Recon a chart BEFORE installing (never install blind)

```bash
# inspect what a chart actually deploys and what you can tune
helm show chart bitnami/postgresql
helm show values bitnami/postgresql > values.yaml     # the full default surface
helm show readme bitnami/postgresql

# render locally — the single most useful audit step. No cluster needed.
helm template rel bitnami/postgresql -f values.yaml | less
helm template rel bitnami/postgresql --show-only templates/statefulset.yaml
```

`helm template` does **client-side** rendering only — it will NOT run lookup functions or admission webhooks. For a render that reflects cluster state, use `helm install --dry-run=server`.

---

## 2. Install / upgrade — the idempotent daily verb

```bash
# the one command you run 90% of the time: install-or-upgrade, atomic, waits for ready
helm upgrade --install <rel> <chart> \
  -n <ns> --create-namespace \
  -f values.yaml --set image.tag=v2.1.0 \
  --rollback-on-failure --timeout 5m --wait
```

```bash
# dry-run flavors (know the difference)
helm upgrade --install <rel> <chart> --dry-run=client    # local render, no API calls
helm upgrade --install <rel> <chart> --dry-run=server    # apiserver validates + runs lookups

# force server-side apply on a MIGRATED (Helm 3) release
helm upgrade <rel> <chart> --server-side --force-conflicts=false
```

Precedence of values (last wins): chart `values.yaml` < `-f a.yaml` < `-f b.yaml` < `--set` < `--set-string`/`--set-file`/`--set-json`. `--set` splits on `.` and `,` — use `--set-string` for values with dots/commas (image digests, CIDRs) or they'll be mangled.

```bash
# --set gotchas
--set 'nodeSelector.disktype=ssd'
--set-string 'podAnnotations.checksum=abc.123,def'    # keep dots/commas literal
--set-json 'resources={"limits":{"cpu":"2"}}'         # structured values without a file
--set-file config.ini=./app.ini                       # inject file contents as a value
```

`--rollback-on-failure` (formerly `--atomic`) auto-reverts a failed upgrade — but it also **deletes** resources a partial install created. On first-ever install of a stateful chart, a failure + rollback can drop a freshly-made PVC. Know what you're deploying.

---

## 3. Release lifecycle & history

```bash
helm list -n <ns>                          # deployed releases
helm list -A -a                            # ALL namespaces, ALL states (incl. failed/pending)
helm status <rel> -n <ns> --show-resources # resources + NOTES.txt

helm history <rel> -n <ns>                 # revision table
helm get values <rel> -n <ns>              # user-supplied values for current revision
helm get values <rel> -n <ns> --all --revision 4   # ALL computed values at revision 4
helm get manifest <rel> -n <ns>            # exact YAML currently applied
helm get hooks <rel> -n <ns>
```

```bash
# rollback to a known-good revision
helm rollback <rel> 4 -n <ns> --wait --timeout 5m
```

A release stuck in `pending-upgrade`/`pending-install` blocks the next upgrade. It usually means a prior run was killed mid-flight. Roll back to the last deployed revision, or (last resort) delete the stuck release secret `sh.helm.release.v1.<rel>.v<N>` — but that loses history and can orphan resources.

---

## 4. Diff, drift & safe change (install helm-diff — non-negotiable)

```bash
# preview EXACTLY what an upgrade changes vs the live release (helm-diff plugin)
helm plugin install https://github.com/databus23/helm-diff
helm diff upgrade <rel> <chart> -n <ns> -f values.yaml     # red/green before you commit

# detect drift: what changed in-cluster vs what Helm thinks is deployed
helm diff upgrade <rel> <chart> -n <ns> -f values.yaml --context 3
```

With Helm 4 SSA, out-of-band changes (operators, HPA, manual kubectl) no longer silently clobber on upgrade — you get **field-ownership conflict errors** instead. Resolve by fixing ownership or passing `--force-conflicts=true` **deliberately**, not reflexively.

---

## 5. Authoring & validating charts

```bash
helm create <chart>                        # scaffold
helm lint <chart> --strict                 # fail on warnings
helm template <chart> | kubeconform -strict -summary   # schema-validate rendered output

# unit-test templates without a cluster (helm-unittest plugin)
helm plugin install https://github.com/helm-unittest/helm-unittest
helm unittest <chart>
```

```bash
# dependency management (subcharts)
helm dependency update <chart>             # resolve + download to charts/, writes Chart.lock
helm dependency build <chart>              # rebuild from existing Chart.lock (CI reproducibility)
```

```yaml
# values.schema.json gives you --set validation + fail-fast on bad inputs. Ship one.
# Chart.yaml apiVersion: v2 is current. dependencies live in Chart.yaml (not requirements.yaml — that's Helm 2, gone).
```

Template debugging:
```bash
helm template <chart> --debug              # dumps rendered YAML + errors with source lines
helm install <rel> <chart> --dry-run --debug -n <ns>
# common footgun: indentation from nindent/toYaml. Use {{ toYaml .Values.x | nindent 8 }}, not indent.
```

---

## 6. Packaging & distribution (OCI-first)

```bash
helm package <chart> --version 2.1.0 --app-version 1.4.0

# push to an OCI registry (the modern path; classic index.yaml repos are legacy)
helm push api-2.1.0.tgz oci://ghcr.io/org/charts

# install by OCI digest for immutability (supply-chain hardening)
helm install <rel> oci://ghcr.io/org/charts/api --version 2.1.0
```

```bash
# provenance / signing
helm package <chart> --sign --key '<keyname>' --keyring ~/.gnupg/secring.gpg
helm verify api-2.1.0.tgz
helm install <rel> <chart> --verify        # refuse unsigned/tampered charts
```

For real supply-chain assurance, pair with **cosign** on the OCI artifact and verify signatures in admission (sigstore policy-controller / Kyverno). Chart `--verify` alone only checks the provenance file.

---

## 7. Uninstall & cleanup

```bash
helm uninstall <rel> -n <ns> --keep-history   # keeps revision records (release shows 'uninstalled')
helm uninstall <rel> -n <ns> --wait           # block until resources gone

# uninstall does NOT delete PVCs from StatefulSets (persistentVolumeClaimRetentionPolicy / CRDs).
# CRDs installed via crds/ dir are NEVER removed by Helm — remove them manually if intended.
kubectl get pvc,crd -n <ns> -l app.kubernetes.io/instance=<rel>
```

Helm **never** deletes CRDs it installed from the `crds/` directory (by design — prevents cross-release data loss). Clean them up explicitly and only when no other release depends on them.

---

## 8. Reporting / remediation angle

```text
FINDING:   release running with default chart values in prod (e.g. no resource limits, root fs)
EVIDENCE:  helm get values <rel> -n prod --all | grep -E 'limits|runAsNonRoot|readOnlyRootFilesystem'
RISK:      noisy-neighbor eviction, weak container isolation
FIX:       pin a reviewed values.yaml in git; enforce via values.schema.json + PSA/Kyverno
VERIFY:    helm diff upgrade shows no unexpected drift; policy engine passes rendered output
```

```text
FINDING:   charts installed from classic HTTP repo, unpinned, unsigned
RISK:      supply-chain tampering / silent upstream change
FIX:       move to OCI + digest pinning + cosign verify in admission; enable helm --verify
VERIFY:    install references oci://...@sha256:...; policy-controller blocks unsigned artifacts
```

---

## Tool → phase map

```text
Setup           : helm repo add/update, helm registry login (domain-only), plugin install
Recon           : helm show chart/values/readme, helm template, --dry-run=server
Change          : helm upgrade --install --rollback-on-failure --wait, helm diff upgrade
Lifecycle       : helm list -A -a, status, history, get values/manifest, rollback
Authoring       : helm create/lint/template, helm unittest, dependency update/build
Distribute      : helm package/push (OCI), --sign/--verify, cosign + admission policy
Cleanup         : helm uninstall (--keep-history), manual PVC/CRD cleanup
Migration       : Helm 3->4 in-place; watch SSA latching + flag renames
```

## Quick index

```bash
helm upgrade --install <rel> <chart> -n <ns> -f values.yaml --rollback-on-failure --wait  # ship
helm diff upgrade <rel> <chart> -n <ns> -f values.yaml       # preview change (plugin)
helm template <rel> <chart> -f values.yaml | kubeconform -strict -summary  # render+validate
helm list -A -a                                              # every release, every state
helm history <rel> -n <ns>; helm rollback <rel> <N> -n <ns>  # revert
helm get values <rel> -n <ns> --all                          # what's actually set
helm show values <chart> > values.yaml                       # tunable surface
helm registry login ghcr.io -u <user>                        # OCI (domain only in v4)
helm upgrade <rel> <chart> --server-side --force-conflicts=false  # force SSA on migrated release
```
