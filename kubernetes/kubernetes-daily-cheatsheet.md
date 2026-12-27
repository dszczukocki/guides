> **AUTHORIZATION / LEGAL** — Every command here is for clusters you **own or are explicitly authorized to operate/test**. Reading secrets, exec-ing into pods, draining nodes, editing RBAC, and dumping cluster state are privileged actions. Unauthorized access or modification of systems you don't control is illegal. Know your change-management and blast radius before running anything that mutates state.

# Kubernetes Daily Cheatsheet (Operator Grade)

Facts current as of **2026-08-30**. Upstream latest: **v1.37.0** (2026-08-26). Supported minors: **1.35–1.37** (N-2 policy).
Version skew: `kubelet`/`kube-proxy` up to **3** minors behind `kube-apiserver`; `kubectl` within **±1** minor of apiserver.

---

## 0. Setup — context, config, shell ergonomics

```bash
# show merged kubeconfig (redacts nothing — treat output as sensitive)
kubectl config view --minify

# list / switch contexts
kubectl config get-contexts
kubectl config use-context <ctx>

# pin a namespace to the current context (stop typing -n everywhere)
kubectl config set-context --current --namespace=<ns>

# raw apiserver you're pointed at + who you are
kubectl cluster-info
kubectl auth whoami          # v1.28+ ; prints your username/groups
```

```bash
# alias + completion — the single biggest daily speedup
alias k=kubectl
source <(kubectl completion bash)      # or zsh
complete -o default -F __start_kubectl k
```

```bash
# kubeconfig precedence: --kubeconfig flag > $KUBECONFIG > ~/.kube/config
# merge multiple configs for a session
export KUBECONFIG=~/.kube/config:~/.kube/prod.yaml
kubectl config get-contexts
```

Recommended companions: `kubectx`/`kubens` (fast switching), `kube-ps1` (prompt shows ctx/ns), `stern` (multi-pod logs), `k9s` (TUI). [UNCERTAIN] exact latest versions of these — check each repo's releases.

---

## 1. Recon — discover what's actually in the cluster

```bash
# what API resources exist here (incl. CRDs) + their short names + verbs
kubectl api-resources
kubectl api-resources --namespaced=true --verbs=list -o name
kubectl api-versions                     # served group/versions

# self-document any resource/field without leaving the terminal
kubectl explain pod.spec.containers.securityContext --recursive
```

```bash
# broad sweep of a namespace (note: 'all' does NOT include secrets, cm, ingress, rbac, crds)
kubectl get all -n <ns>

# genuinely everything (heavy — scope it)
kubectl get $(kubectl api-resources --verbs=list --namespaced -o name | paste -sd, -) -n <ns> --ignore-not-found

# cross-namespace inventory
kubectl get pods -A -o wide
```

```bash
# label / field selectors — your primary filter, not grep
kubectl get pods -A -l 'app in (api,web),tier!=canary'
kubectl get pods --field-selector status.phase=Running,spec.nodeName=<node>
# non-running pods anywhere (fast triage)
kubectl get pods -A --field-selector 'status.phase!=Running,status.phase!=Succeeded'
```

Limits: `--field-selector` only supports fields the apiserver indexes (mostly `metadata.*`, `status.phase`, `spec.nodeName`). Everything else → filter with `-o jsonpath` / `jq`, not field selectors.

---

## 2. Core work — apply, diff, rollout, scale

```bash
# declarative is the default posture; preview before you touch prod
kubectl diff -f manifest.yaml            # server-side diff of what WOULD change
kubectl apply -f manifest.yaml --server-side --field-manager=<you>
kubectl apply -k ./overlays/prod         # kustomize built into kubectl

# who owns which fields (server-side apply conflicts live here)
kubectl get deploy <d> -o yaml --show-managed-fields | less
```

```bash
# dry-run to generate/validate manifests (client = local render, server = apiserver-validated)
kubectl create deploy web --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
kubectl apply -f web.yaml --dry-run=server
```

```bash
# rollout control
kubectl rollout status deploy/<d> --timeout=120s
kubectl rollout history deploy/<d>
kubectl rollout history deploy/<d> --revision=3      # see the pod template of a revision
kubectl rollout undo deploy/<d> --to-revision=3
kubectl rollout restart deploy/<d>                   # re-pull config/secrets, no spec change

# scale
kubectl scale deploy/<d> --replicas=5
kubectl scale deploy/<d> --replicas=3 --current-replicas=5    # optimistic guard
```

```bash
# surgical edits without an editor round-trip
kubectl set image deploy/<d> app=myimg:v2 --record=false
kubectl patch deploy <d> --type=json -p '[{"op":"replace","path":"/spec/replicas","value":4}]'
kubectl patch deploy <d> --type=merge -p '{"spec":{"paused":true}}'
```

`--record` is **deprecated** (removed in newer clients); use `--field-manager` + git for provenance instead. `kubectl edit` writes on save — a bad save can wedge a controller; prefer `patch`/`apply` in prod.

---

## 3. Debug — logs, exec, events, ephemeral containers

```bash
# logs: previous crash, follow, multi-container, since-time
kubectl logs <pod> -c <container> --previous
kubectl logs -f <pod> --since=15m --timestamps
kubectl logs -l app=api --all-containers --max-log-requests=20 --prefix   # fan out across pods

# events are the truth for scheduling/pull/OOM failures — sort them
kubectl get events -A --sort-by=.lastTimestamp | tail -40
kubectl get events --field-selector reason=OOMKilling -A
```

```bash
# exec / interactive
kubectl exec -it <pod> -c <c> -- sh -c 'id; env | sort'

# debug a running pod WITHOUT rebuilding the image — ephemeral container (stable since v1.25)
kubectl debug -it <pod> --image=busybox:1.36 --target=<container> -- sh

# debug a node by scheduling a privileged pod into its host namespaces
kubectl debug node/<node> -it --image=busybox -- chroot /host

# clone a crashlooping pod with the command swapped so it stays up
kubectl debug <pod> -it --copy-to=<pod>-dbg --container=<c> -- sh
```

```bash
# copy files in/out (needs tar in the container image; fails silently-ish without it)
kubectl cp <ns>/<pod>:/var/log/app.log ./app.log -c <c>
```

Common "why is my pod dead" ladder:
```text
Pending          -> kubectl describe pod  (Events: taints, insufficient cpu/mem, no PV)
ImagePullBackOff -> describe (registry auth / typo'd tag / rate limit)
CrashLoopBackOff -> logs --previous (app exit) ; describe (liveness probe killing it)
OOMKilled        -> describe (State/Last State) ; raise limits or fix leak
CreateContainerConfigError -> missing secret/configmap referenced by env/volume
```

---

## 4. Resource pressure & scheduling

```bash
# live usage (needs metrics-server installed)
kubectl top nodes
kubectl top pods -A --sort-by=memory
kubectl top pods <pod> --containers

# what's actually requested vs allocatable on a node
kubectl describe node <node> | sed -n '/Allocated resources/,/Events/p'

# HPA state (why isn't it scaling?)
kubectl get hpa -A
kubectl describe hpa <h>          # look at metrics + conditions (ScalingLimited, etc.)
```

```bash
# find the resource hogs via jsonpath (no requests set = scheduling roulette)
kubectl get pods -A -o custom-columns=\
'NS:.metadata.namespace,POD:.metadata.name,CPUreq:.spec.containers[*].resources.requests.cpu,MEMreq:.spec.containers[*].resources.requests.memory'
```

`kubectl top` reads metrics-server, **not** Prometheus — if it errors, metrics-server is missing/unhealthy, not your cluster.

---

## 5. RBAC & security (the DevSecOps core)

```bash
# can I? — the single most useful authz command
kubectl auth can-i create pods -n prod
kubectl auth can-i '*' '*' --all-namespaces        # am I effectively cluster-admin?
kubectl auth can-i list secrets --as=system:serviceaccount:prod:api-sa -n prod

# enumerate what a subject can do (kubectl-who-can / rbac-tool are better for reverse lookups)
kubectl auth can-i --list --as=system:serviceaccount:prod:api-sa -n prod
```

```bash
# find over-privileged bindings fast
kubectl get clusterrolebindings -o json | \
  jq -r '.items[] | select(.roleRef.name=="cluster-admin") |
         "\(.metadata.name): \(.subjects // [] | map(.kind+"/"+.name) | join(","))"'

# roles that grant secret access
kubectl get clusterroles -o json | \
  jq -r '.items[] | select(.rules[]?.resources[]? == "secrets") | .metadata.name'
```

```bash
# secrets — decode WITHOUT dumping to shell history casually
kubectl get secret <s> -o jsonpath='{.data.password}' | base64 -d; echo
# rotate a serviceaccount token (short-lived, audience-scoped — preferred over static)
kubectl create token <sa> --duration=1h --audience=<aud>
```

```bash
# pod security posture spot-checks
# containers running as root
kubectl get pods -A -o json | jq -r '.items[] |
  select(.spec.securityContext.runAsNonRoot != true) |
  "\(.metadata.namespace)/\(.metadata.name)"'
# privileged / hostPath / hostNetwork
kubectl get pods -A -o json | jq -r '.items[] | select(
  (.spec.containers[].securityContext.privileged==true) or
  .spec.hostNetwork==true or
  (.spec.volumes[]?.hostPath!=null)) | "\(.metadata.namespace)/\(.metadata.name)"'
```

Remediation angle: enforce with **Pod Security Admission** (`pod-security.kubernetes.io/enforce=restricted` label on the namespace) or a policy engine (Kyverno / OPA Gatekeeper). PodSecurityPolicy is **gone** (removed in 1.25) — if a doc mentions PSP, it's stale.

```bash
# turn on restricted PSA for a namespace
kubectl label ns <ns> \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/warn=restricted --overwrite
```

---

## 6. Networking

```bash
# service -> endpoints (empty endpoints = selector mismatch or unready pods)
kubectl get svc <svc> -o wide
kubectl get endpointslices -l kubernetes.io/service-name=<svc>   # EndpointSlices, not legacy Endpoints

# DNS + connectivity test from inside the cluster
kubectl run netcheck --rm -it --image=nicolaka/netshoot --restart=Never -- \
  sh -c 'nslookup <svc>.<ns>.svc.cluster.local; curl -sS -m5 http://<svc>.<ns>:80/'
```

```bash
# port-forward for local debugging (svc or pod)
kubectl port-forward svc/<svc> 8080:80
kubectl port-forward deploy/<d> 5432:5432

# is a NetworkPolicy blocking me? list what applies to a pod's labels
kubectl get netpol -n <ns> -o wide
kubectl describe netpol <np> -n <ns>
```

Gotcha: NetworkPolicies only take effect if your CNI enforces them (Calico/Cilium yes; some managed defaults no-op). An "applied" policy that changes nothing usually means the CNI isn't enforcing. **Ingress/Gateway API**: `Ingress` is stable but frozen; new work should target **Gateway API** (`gateway.networking.k8s.io`, GA since 1.29+). [UNCERTAIN] confirm your controller (nginx/Istio/Cilium) supports the Gateway version you're writing.

---

## 7. Storage

```bash
kubectl get pv,pvc -A
# PVC stuck Pending -> describe for provisioner/storageclass issues
kubectl describe pvc <pvc> -n <ns>
kubectl get storageclass                 # which is (default)?

# a PV stuck Terminating is almost always a finalizer or a still-attached volume
kubectl get pv <pv> -o jsonpath='{.metadata.finalizers}'; echo
```

Reclaim policy matters: `Retain` keeps data after PVC deletion (manual cleanup); `Delete` destroys the backing volume. Check before you `kubectl delete pvc`.

---

## 8. Cluster / node maintenance

```bash
# drain safely before node maintenance
kubectl cordon <node>                                    # stop new scheduling
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data --grace-period=120
# ...maintenance...
kubectl uncordon <node>

# taints (repel pods unless they tolerate)
kubectl taint nodes <node> key=value:NoSchedule
kubectl taint nodes <node> key=value:NoSchedule-          # trailing - removes it
```

```bash
# node health at a glance
kubectl get nodes -o wide
kubectl describe node <node> | sed -n '/Conditions/,/Addresses/p'   # DiskPressure/MemoryPressure/PIDPressure
```

`--delete-emptydir-data` will **lose** emptyDir contents on drained pods — confirm nothing critical lives there. PodDisruptionBudgets can block a drain; check `kubectl get pdb -A` if drain hangs.

---

## 9. Output, reporting & scripting

```bash
# jsonpath — surgical extraction (whitespace/newlines with range)
kubectl get pods -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.podIP}{"\n"}{end}'

# custom-columns — readable tables for reports
kubectl get pods -A -o custom-columns=\
'NS:.metadata.namespace,POD:.metadata.name,NODE:.spec.nodeName,RESTARTS:.status.containerStatuses[0].restartCount'

# sort + wide + watch
kubectl get pods -A --sort-by=.status.containerStatuses[0].restartCount
kubectl get pods -w -o wide
```

```bash
# wait — gate scripts/CI on real readiness instead of sleep
kubectl wait --for=condition=Available deploy/<d> --timeout=180s
kubectl wait --for=condition=Ready pod -l app=api --timeout=120s
kubectl wait --for=delete pod/<pod> --timeout=60s
# v1.31+: wait on arbitrary jsonpath
kubectl wait --for=jsonpath='{.status.phase}'=Running pod/<pod>
```

```bash
# full backup/export of live objects (strip runtime noise for git)
kubectl get deploy <d> -o yaml | \
  kubectl neat 2>/dev/null || kubectl get deploy <d> -o yaml    # 'kubectl neat' plugin cleans managedFields/status
```

Reporting finding template:
```text
FINDING:   <what> (e.g., 3 workloads in prod run as UID 0)
EVIDENCE:  <the exact kubectl/jq command + trimmed output>
RISK:      container escape / host compromise blast radius
FIX:       set securityContext.runAsNonRoot=true; enforce PSA=restricted on ns
VERIFY:    re-run the jq root-scan; expect empty result
```

---

## Tool → phase map

```text
Setup / context     : kubectl config, kubectx, kubens, kube-ps1
Recon               : kubectl api-resources / explain / get -l / -A
Core work           : kubectl apply --server-side, diff, kustomize (-k), rollout, scale, patch
Debug               : kubectl logs / exec / debug (ephemeral), events, stern, k9s
Resource pressure   : kubectl top (metrics-server), describe node, hpa
Security / RBAC      : kubectl auth can-i --list, create token, jq scans, PSA labels, Kyverno/Gatekeeper
Networking          : kubectl get svc/endpointslices/netpol, netshoot, port-forward, Gateway API
Storage             : kubectl get pv/pvc/sc, describe pvc, finalizer checks
Node maintenance    : kubectl cordon/drain/uncordon, taint, pdb
Reporting           : jsonpath, custom-columns, wait, kubectl neat, kubectl diff
```

## Quick index — most-reached commands

```bash
kubectl config set-context --current --namespace=<ns>   # stop typing -n
kubectl get pods -A --field-selector status.phase!=Running   # what's broken
kubectl describe pod <pod>                              # why (Events section)
kubectl logs -f <pod> -c <c> --previous                # last crash
kubectl debug -it <pod> --image=busybox --target=<c>   # poke a live pod
kubectl auth can-i --list --as=<subject> -n <ns>       # authz reality
kubectl diff -f m.yaml && kubectl apply -f m.yaml --server-side   # safe change
kubectl rollout status deploy/<d>; kubectl rollout undo deploy/<d>   # ship / revert
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data     # maintenance
kubectl get events -A --sort-by=.lastTimestamp | tail -40           # cluster truth
```
