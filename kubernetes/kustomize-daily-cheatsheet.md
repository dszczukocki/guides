> **AUTHORIZATION / LEGAL** — These commands render and apply manifests to clusters you **own or are explicitly authorized to operate**. `kustomize build | kubectl apply` mutates cluster state; `--load-restrictor LoadRestrictionsNone` and remote bases pull and execute config you may not control. Review rendered output before applying. Unauthorized changes to systems you don't own are illegal.

# Kustomize Daily Cheatsheet (Operator Grade)

Facts current as of **2026-08-30**. Standalone latest: **kustomize v5.8.1** (Feb 2026). Built-in `kubectl -k` ships an **older embedded** kustomize — versions drift; for anything using newer fields, use the **standalone binary**, not `kubectl -k`.

```bash
# which kustomize is which — they are NOT the same version
kustomize version
kubectl version --client -o yaml | grep -i kustomize   # embedded build in your kubectl
```

Core model: **template-free**. A `base` holds plain K8s YAML; `overlays` patch it per environment. No Go templating, no new DSL — just YAML + transformers.

---

## 0. Setup & scaffolding

```bash
# create a kustomization from existing manifests in the dir
kustomize create --autodetect --recursive

# add resources/labels without hand-editing
kustomize edit add resource deployment.yaml service.yaml
kustomize edit set image myapp=myrepo/myapp:v2.1.0
kustomize edit set namespace prod
```

Canonical layout:
```text
base/
  kustomization.yaml        # resources + shared transformers
  deployment.yaml
  service.yaml
overlays/
  dev/kustomization.yaml    # resources: [../../base] + dev patches
  prod/kustomization.yaml   # resources: [../../base] + prod patches
```

---

## 1. Render & inspect (do this before every apply)

```bash
# render to stdout — the ONLY source of truth for what ships
kustomize build overlays/prod
kubectl kustomize overlays/prod            # built-in equivalent (older engine)

# render + apply in one pipe (server-side apply preferred)
kustomize build overlays/prod | kubectl apply --server-side -f -

# diff rendered output against the live cluster before applying
kustomize build overlays/prod | kubectl diff -f -
```

```bash
# remote base (git) — pin to a ref, never float on a branch in prod
kustomize build 'https://github.com/org/repo//manifests/base?ref=v1.4.2'
```

Remote bases execute whatever that repo says. Pin `?ref=<tag/sha>`, never `?ref=main`. Supply-chain risk is real here.

---

## 2. Field syntax — current vs deprecated (this is where teams get burned)

kustomize v5 **deprecated** several v2/v3 fields. `build` still honors most for now but emits warnings; new files should use the current form.

```yaml
# CURRENT (v5) — unified patches block
patches:
  - path: patch-resources.yaml
    target:
      kind: Deployment
      labelSelector: "app=api"
  - patch: |-                       # inline strategic-merge or JSON6902
      - op: replace
        path: /spec/replicas
        value: 4
    target: { kind: Deployment, name: api }
```

```text
# DEPRECATED -> use instead:
patchesStrategicMerge:  ->  patches: (with path:)
patchesJson6902:        ->  patches: (with patch:/path: + target:)
bases:                  ->  resources:
vars:                   ->  replacements:
commonLabels:           ->  labels: (with includeSelectors: true)
commonAnnotations:      ->  labels:/annotations equivalents still ok, but prefer 'labels'
```

```yaml
# labels vs the old commonLabels — labels does NOT touch selectors unless you say so
labels:
  - pairs:
      team: platform
    includeSelectors: false        # true = also writes into spec.selector (immutable field! danger)
```

Gotcha: setting `includeSelectors: true` (old `commonLabels` behavior) writes into `spec.selector.matchLabels`, which is **immutable** on existing Deployments — the apply will be rejected. Keep app-identity labels out of selectors after first deploy.

---

## 3. Generators — configMap & secret

```yaml
configMapGenerator:
  - name: app-config
    literals:
      - LOG_LEVEL=info
    files:
      - app.properties
    envs:
      - config.env
secretGenerator:
  - name: db-creds
    type: Opaque
    envs: [db.env]
generatorOptions:
  disableNameSuffixHash: false      # keep the hash — it forces rollouts on config change
```

The **name-suffix hash** is the point: change the CM/Secret content → new name → Deployment references new name → automatic rollout. Disabling it means config changes **silently don't restart pods**. Only disable for CMs referenced by name elsewhere (e.g. by an Ingress controller).

```bash
# secretGenerator writes plaintext into rendered YAML — never commit rendered output,
# and prefer external secret operators (External Secrets, Sealed Secrets) for real secrets.
```

---

## 4. Patching patterns (the daily work)

```yaml
# strategic merge — natural for adding/overriding fields on a known resource
patches:
  - path: increase-replicas.yaml     # a partial Deployment with same name/kind
```

```yaml
# JSON6902 — precise ops (add/remove/replace/move/copy), needed for arrays & deletes
patches:
  - target: { kind: Deployment, name: api }
    patch: |-
      - op: add
        path: /spec/template/spec/containers/0/env/-
        value: { name: FEATURE_X, value: "on" }
      - op: remove
        path: /spec/template/spec/containers/0/livenessProbe
```

```yaml
# target by selector to hit many resources at once
patches:
  - target:
      kind: Deployment
      labelSelector: "tier=backend"
      annotationSelector: "inject=true"
    patch: |-
      - op: add
        path: /spec/template/metadata/labels/sidecar
        value: "enabled"
```

JSON6902 array index gotcha: `/containers/0/...` is positional. If a base reorders containers, your patch hits the wrong one silently. Prefer strategic merge (matches by container `name`) when patching a specific container.

---

## 5. Cross-cutting transformers

```yaml
namespace: prod                     # sets ns on all namespaced resources
namePrefix: prod-                   # prod-api, prod-web...
nameSuffix: -v2
images:
  - name: myrepo/api                # match by image name...
    newTag: v2.1.0                  # ...bump tag
    newName: myrepo/api-canary      # ...or repoint entirely
replicas:
  - name: api
    count: 5
```

```yaml
# replacements — the v5 successor to vars; copy a value from one field into others
replacements:
  - source: { kind: ConfigMap, name: app-config, fieldPath: data.VERSION }
    targets:
      - select: { kind: Deployment, name: api }
        fieldPaths: [spec.template.metadata.labels.version]
```

`vars` is deprecated and never worked inside patched values reliably — migrate to `replacements`, which resolves against the **rendered** output.

---

## 6. Components — reusable, composable overlays

```yaml
# overlays/prod/kustomization.yaml
components:
  - ../../components/monitoring
  - ../../components/hpa
```

```yaml
# components/monitoring/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1alpha1
kind: Component               # NOTE: kind is Component, not Kustomization
resources: [servicemonitor.yaml]
patches: [{ path: add-scrape-annotations.yaml }]
```

Components differ from bases: they're **applied in order** and can be conditionally included per overlay (feature flags for infra). Use them for opt-in concerns (monitoring, HPA, mTLS) instead of copy-pasting patches across overlays.

---

## 7. Validation, CI & troubleshooting

```bash
# fail CI on drift between committed rendered output and a fresh render
diff <(kustomize build overlays/prod) rendered/prod.yaml

# schema-validate the rendered output (kubeconform is the maintained kubeval successor)
kustomize build overlays/prod | kubeconform -strict -summary

# policy-gate rendered output (conftest/OPA or kyverno CLI)
kustomize build overlays/prod | conftest test -
kustomize build overlays/prod | kyverno apply policies/ --resource -
```

```bash
# when a build fails or a patch "does nothing":
kustomize build overlays/prod --enable-alpha-plugins   # if using generators/transformers plugins
# accumulation errors ("may not add resource with an already registered id") =
#   two resources with same group/kind/name/ns across base+overlay. Rename or use a patch, not a 2nd resource.
```

```bash
# load restrictor: by default kustomize refuses files OUTSIDE the kustomization root
# (path traversal guard). Only loosen it if you understand the exposure:
kustomize build overlays/prod --load-restrictor LoadRestrictionsNone
```

`kubeval` is **abandoned** — use **kubeconform**. If a strategic-merge patch appears ignored, the patch's `name`/`kind` didn't match a resource, or the field needs a JSON6902 op (arrays, deletions).

---

## 8. Reporting / remediation angle

```text
FINDING:   secretGenerator emits plaintext creds into rendered manifests committed to git
EVIDENCE:  kustomize build overlays/prod | grep -A2 'kind: Secret'
RISK:      credential leak via VCS history / CI artifact retention
FIX:       replace secretGenerator with External Secrets Operator or Sealed Secrets;
           scrub git history; rotate exposed creds
VERIFY:    render again; no kind: Secret with populated data.* in output
```

```text
FINDING:   remote base pinned to ?ref=main (floating)
RISK:      upstream change silently alters prod topology on next render
FIX:       pin ?ref=<tag-or-sha>; add renovate/dependabot to bump deliberately
VERIFY:    grep 'ref=' overlays/**/kustomization.yaml -> all pinned to immutable refs
```

---

## Tool → phase map

```text
Scaffold        : kustomize create/edit
Render/inspect  : kustomize build, kubectl kustomize, kubectl diff -f -
Patch           : patches (strategic-merge + JSON6902), target selectors
Cross-cut       : namespace/namePrefix/images/replicas/labels/replacements
Compose         : components (kind: Component), remote bases (pinned)
Config/secrets  : configMapGenerator/secretGenerator (+ hash), External Secrets for real creds
Validate/CI     : kubeconform, conftest/kyverno, diff vs committed render
Apply           : kustomize build | kubectl apply --server-side -f -
```

## Quick index

```bash
kustomize build overlays/prod                                   # render (source of truth)
kustomize build overlays/prod | kubectl diff -f -               # preview change
kustomize build overlays/prod | kubectl apply --server-side -f - # ship
kustomize edit set image app=repo/app:v2                        # bump image
kustomize build overlays/prod | kubeconform -strict -summary    # validate
kustomize build 'https://github.com/org/repo//base?ref=v1.4.2'  # pinned remote base
kustomize version                                               # standalone version (≠ kubectl's)
```
