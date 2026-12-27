# Kubernetes, IaC and observability

A backend developer in 2026 ships to Kubernetes, and often owns the YAML, the pipeline and the dashboards. Most developers use these systems as a black box. The four projects below open the box. You write a controller, you enforce policy at the API server, you build a small production-like platform from code, and you instrument services so that you can prove they are healthy. The skills transfer to platform-engineering and SRE work, and to interviews about "what happens when I run `kubectl apply`".

## Related guides in this repository
These guides help with the projects:
- [Kubernetes daily cheatsheet](../kubernetes/kubernetes-daily-cheatsheet.md), [Helm cheatsheet](../kubernetes/helm-daily-cheatsheet.md), [Kustomize cheatsheet](../kubernetes/kustomize-daily-cheatsheet.md)
- [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md) and [PromQL and Grafana tutorial](../promql-grafana-socratic-tutorial.md)

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Kubernetes operator in Go](#1-kubernetes-operator-in-go) | L | ★★★ | client-go, informers, workqueue, controller-runtime, CRD, finalizers, envtest |
| 2 | [Admission control and policy as code](#2-admission-control-and-policy-as-code) | M | ★★☆ | admission webhooks, TLS, cert-manager, ValidatingAdmissionPolicy (CEL), Kyverno, policy tests |
| 3 | [GitOps mini-platform on a VPS](#3-gitops-mini-platform-on-a-vps) | L | ★★☆ | OpenTofu, k3s, Argo CD or Flux, cert-manager, SOPS, host hardening, backups |
| 4 | [OpenTelemetry observability stack with SLOs](#4-opentelemetry-observability-stack-with-slos) | M | ★★☆ | OTel SDK and agent, Collector, Tempo, Loki, Prometheus, Grafana, tail sampling, burn-rate alerts |

Recommended order: 1 and 2 teach the API server from the inside. 3 is independent and costs a small monthly fee. 4 is independent and runs on a laptop. If you want one first project, choose 4 (runs on a laptop, no cost; its MVP is already large, so skip the optional steps at first) or 3 (most visible result). Project 1 is the hardest. Do it after you know Go (see [Go projects](go.md)).

Safety note for all projects: run experiments on a local `kind` cluster or on your own VPS. Never test webhooks or policies on a shared or production cluster. A broken admission webhook can block all changes in a cluster.

---

## 1. Kubernetes operator in Go

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Basic Go (see [gitq](go.md#1-gitq-multi-repo-status-cli) and [link checker](go.md#2-concurrent-link-checker-for-docs-sites)). Daily `kubectl` use. `kind` needs a container runtime on your Mac, such as Docker Desktop, OrbStack or Colima.

### Description
You build a Kubernetes operator in two stages. In stage one you write a tiny controller with the raw `client-go` library. It watches Pods (or ConfigMaps) with an informer and processes events from a workqueue. In stage two you build a real operator with kubebuilder and controller-runtime. The operator manages one custom resource. Two good choices are `StaticSite` (a Deployment, a Service and a ConfigMap with HTML, created from one small object) and `Backup` (a CronJob that dumps a database to object storage).

Operators exist everywhere in industry: the Prometheus Operator, cert-manager, Strimzi (Kafka), CloudNativePG and Argo CD are all controllers that reconcile custom resources. Platform teams write internal operators to give developers a simple API on top of many low-level objects.

### Why this project is worth it
- You learn how Kubernetes really works. Every built-in controller (Deployment, ReplicaSet, Job) uses the same pattern as your operator: watch, compare desired state with actual state, act, repeat.
- You learn the level-triggered model. A reconcile function must be idempotent and must not depend on which event woke it. This is the most important mental model of the platform, and it is useful for any distributed system.
- You learn what the high-level framework hides. After stage one, the kubebuilder code is no magic.
- Operator knowledge is a clear differentiator for platform-engineer and SRE roles. Java developers can use it to write better Helm charts and to debug "why does my Deployment not scale".

### Suggested tech stack
- Go (current stable release) — the language of Kubernetes and of all its tooling.
- `client-go` (stage one) — the official client library. You use `cache.NewSharedIndexInformer` (or the generated informer factory) and `workqueue` from `k8s.io/client-go/util/workqueue`.
- kubebuilder and `controller-runtime` (stage two) — the common framework. It generates the project, CRD manifests (through `controller-gen`) and a test setup.
- `envtest` (from controller-runtime) — starts a real `kube-apiserver` and `etcd` without kubelet or nodes. Fast integration tests. You download the binaries with `setup-envtest`.
- `kind` — a local cluster in containers, for end-to-end tests.
- `kubectl`, `k9s` (optional) — to watch objects during development.

### Expected outcomes
- Stage one: a program that prints a line for every Pod add, update and delete, retries failed items with a rate-limited queue, and stops cleanly on `SIGINT`.
- Stage two: a CRD with a `spec` and a `status`. `kubectl apply -f site.yaml` creates all child objects. Edits to the spec update the children. `kubectl delete` removes everything, including external resources if you use a finalizer.
- Status conditions (for example `Ready`) that explain the state to the user.
- A test suite with `envtest` that runs in CI without a full cluster.
- At the end you can explain: what an informer and its cache do and why you do not call the API server in a loop, why the workqueue de-duplicates keys, what level-triggered means, what owner references and garbage collection do, why finalizers exist, why the workqueue never processes the same key in two workers at once, and (after optional step 10) what leader election does when you run several replicas.

### Plan of actions
1. **[Mandatory]** Create a `kind` cluster. Write a Go program that loads kubeconfig, creates a `kubernetes.Clientset` and lists Pods. — done when the program prints the Pod names of `kube-system`.
2. **[Mandatory]** Raw controller. Create a shared informer for Pods with event handlers. In each handler, add only the object key (`namespace/name`) to a `workqueue.TypedRateLimitingInterface` (the generic rate-limiting queue in current client-go). Start N workers. Use `cache.DeletionHandlingMetaNamespaceKeyFunc` to make the key, so that delete events with tombstones work. To make a Pod fail on purpose, let the worker return an error for Pods with a given label. Each worker reads a key, gets the object from the informer's lister (the local cache), prints it, and calls `Forget` and `Done`. — done when creating and deleting a Pod prints the correct lines, and a Pod that fails on purpose is retried with growing delay (`AddRateLimited`).
3. **[Mandatory]** Wait for the cache with `cache.WaitForCacheSync` before the workers start. Handle `SIGINT` with a context. — done when the program starts and stops without a panic or a goroutine leak.
4. **[Mandatory]** Scaffold the operator. Install kubebuilder, run `kubebuilder init` and `kubebuilder create api` for your resource (for example `StaticSite`). Define `spec` fields (such as `replicas`, `html`) and `status` fields. Run `make manifests` and `make install`. — done when `kubectl apply` of a sample object is accepted and `kubectl explain` shows your fields.
5. **[Mandatory]** Write `Reconcile`. Get the object. Create or update a Deployment, Service and ConfigMap with `controllerutil.CreateOrUpdate` (or server-side apply). Set the owner reference with `controllerutil.SetControllerReference`. Declare `Owns(...)` in `SetupWithManager`. — done when changing `spec.replicas` changes the Deployment, and deleting the custom object removes the children through garbage collection.
6. **[Mandatory]** Add status. Set a `Ready` condition with `meta.SetStatusCondition` and an `observedGeneration`. Update the status with the status subresource (`r.Status().Update`). — done when `kubectl get` shows a `READY` column (use `+kubebuilder:printcolumn`) and the condition is `False` with a reason while the Deployment is not available.
7. **[Mandatory]** Add validation in the CRD with `+kubebuilder:validation` markers (for example a minimum for `replicas`). — done when `kubectl apply` of an invalid object fails with a clear message from the API server, before your code runs.
8. **[Mandatory]** Write tests with `envtest`. Create an object, wait with `Eventually` (Gomega), and check that the children exist. Note: `envtest` has no `kube-controller-manager`, so garbage collection through owner references does not run. Do not write tests that expect children to be deleted. Check the owner reference instead. — done when `make test` passes on a clean machine.
9. **[Optional]** Add a finalizer. On delete, run a cleanup step (for example delete a file in a fake external store), then remove the finalizer. — done when deleting the object while the cleanup fails keeps the object in the cluster. Check `metadata.deletionTimestamp` and `metadata.finalizers` (kubectl does not always show `Terminating` for custom resources).
10. **[Optional]** Build the image, deploy the operator to `kind` with `make deploy`, enable leader election and metrics. Run two replicas and kill the leader. — done when the second replica takes over within about 15–20 seconds (the default lease duration is about 15 s).

### Pitfalls and tips
- Never modify objects you read from the informer cache. The cache shares these objects. Call `DeepCopy()` first. A mutation in the cache causes bugs that are very hard to find.
- Reconcile must be idempotent and must handle "object not found". The queue gives you a key, not an event. The object can be gone when you process the key. Return no error in this case (use `client.IgnoreNotFound`).
- Do not write status in the same call as spec. Status is a subresource. Use `r.Status().Update` or `Patch`. A common bug is an endless loop: your status update triggers a new reconcile, which updates the status again. Do not change the status when nothing changed, and consider a `GenerationChangedPredicate` for the spec watch.
- Update conflicts (`the object has been modified`) are normal. Return the error and let the queue retry. Do not hide them with sleeps.
- Do not hold state in the reconciler struct that you cannot rebuild from the cluster. The operator can restart at any time. The cluster is the database.
- Learn the stage-one pattern first. Without it, the markers, `Owns` and `Reconcile(ctx, req)` look like magic and you cannot debug them.
- Mark in your README which Kubernetes and controller-runtime versions you tested. The APIs (for example generic workqueue types) changed in recent releases. Follow the kubebuilder book for the version you install.

### Stretch goals
- Add a conversion webhook and a second API version (`v1alpha1` to `v1beta1`).
- Add a validating webhook with `controller-runtime`, and link it to [Admission control and policy as code](#2-admission-control-and-policy-as-code).
- Expose custom metrics (reconcile duration, errors) and see them in Prometheus ([Prometheus tutorial](../prometheus-metrics-tutorial.md)).
- Package the operator with a Helm chart or Kustomize ([Helm cheatsheet](../kubernetes/helm-daily-cheatsheet.md), [Kustomize cheatsheet](../kubernetes/kustomize-daily-cheatsheet.md)).

---

## 2. Admission control and policy as code

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Daily `kubectl` use. Basic Go (or Java, if you prefer to write the webhook in Java). Helpful: Project 1 (cluster and Go setup), [Your own PKI and mTLS](security.md#1-your-own-pki-and-mtls-between-services) for TLS background.

### Description
Admission control is the step after authentication and authorization and before an object is stored in etcd. You write rules that the cluster enforces for every change. Typical rules: "no container runs as root", "every Deployment has resource limits", "images come only from our registry", "every namespace has an `owner` label". Mutating rules add defaults, for example a standard label or a sidecar.

You build this three times. First, as a validating and a mutating webhook in Go, with TLS certificates from cert-manager. Second, the same validation rules as `ValidatingAdmissionPolicy` (CEL expressions, built into the API server, GA in Kubernetes 1.30). Third, as Kyverno policies. Then you compare the three and test the policies.

Industry anchors: Pod Security Admission, OPA Gatekeeper, Kyverno, and the cloud-provider "policy" products. Compliance checks (CIS, PCI) are often implemented this way.

### Why this project is worth it
- You see that the API server is an extensible pipeline, and you learn where your rules fit: mutating admission, schema validation, validating admission.
- You learn the cost of a webhook: it is a network call in the critical path of every write. A slow or broken webhook can stop a cluster. You learn `failurePolicy`, timeouts and exclusion of system namespaces.
- You learn when to choose in-process CEL (no extra service to run, no TLS) and when you still need a webhook or Kyverno (external data, complex mutation, reports).
- You learn to test policy as code: this is the difference between "a rule in a wiki" and an enforced rule.

### Suggested tech stack
- Go and `net/http` — a small HTTPS server. Use the types from `k8s.io/api/admission/v1` (`AdmissionReview`).
- cert-manager — issues the serving certificate of the webhook and injects the CA bundle into the webhook configuration (annotation `cert-manager.io/inject-ca-from`).
- `kind` — a local cluster.
- `ValidatingAdmissionPolicy` and `ValidatingAdmissionPolicyBinding` — CEL rules in YAML. GA since Kubernetes 1.30.
- Kyverno — policy engine with `ClusterPolicy` (or the newer policy types in current Kyverno releases) and the `kyverno` CLI with `kyverno test`.
- `kubectl` with `--dry-run=server` — to test rules without storing objects.
- Optional: `MutatingAdmissionPolicy` (CEL-based mutation). Its status changes between releases. Check the stage in the Kubernetes version you use before you rely on it, and enable the feature gate only on a test cluster.

### Expected outcomes
- A validating webhook that denies Pods that do not set `securityContext.runAsNonRoot: true` (or `runAsUser` other than 0) or have no resource limits (a webhook cannot see the real user of the image, only the Pod spec), with a clear message to the user.
- A mutating webhook that adds a default label (and optionally a default `securityContext` setting) using a JSONPatch.
- The same validation rules in CEL and in Kyverno, plus a short comparison table (setup effort, expressiveness, performance, failure behaviour, reporting).
- A set of test cases (allowed and denied objects) that runs in CI for all three implementations.
- At the end you can explain: the order of admission phases, what `failurePolicy: Fail` versus `Ignore` means for availability, why a webhook must not intercept its own namespace without care, why the webhook must be idempotent and free of side effects, and what `validationActions` (`Deny`, `Warn`, `Audit`) do.

### Plan of actions
1. **[Mandatory]** Create a `kind` cluster. Install cert-manager. Create a self-signed `Issuer` and a `Certificate` for the Service DNS name of your webhook. — done when the Secret with `tls.crt` and `tls.key` exists.
2. **[Mandatory]** Write the validating webhook in Go. It reads `AdmissionReview` (version `admission.k8s.io/v1`), decodes the Pod, applies the rules and returns an `AdmissionReview` response. The response must copy the request `uid`. — done when unit tests with sample Pod JSON return allowed and denied results with a message.
3. **[Mandatory]** Build the image, load it into `kind`, deploy it with a Deployment and a Service. Create the `ValidatingWebhookConfiguration`. Use `namespaceSelector` (or `objectSelector`) to exclude `kube-system` and the webhook namespace. Set `failurePolicy` and `timeoutSeconds` on purpose. — done when `kubectl run` of a root Pod in a test namespace fails with your message and a good Pod passes. Note: `kubectl run` sets no `securityContext` and no limits, so it is always denied. Create the good Pod with `kubectl apply` of a manifest (or `kubectl run --overrides`).
4. **[Mandatory]** Add the mutating webhook. Return a JSONPatch (`patchType: JSONPatch`, base64 patch). Add a default label. — done when a created Pod shows the label and the webhook is idempotent (a second pass does not change anything).
5. **[Mandatory]** Write the same validation rules as a `ValidatingAdmissionPolicy` with a binding for the test namespaces. Use `validationActions: [Warn]` first, then `[Deny]`. — done when the same test objects get the same decisions without any webhook running.
6. **[Mandatory]** Write the same rules in Kyverno. Set `validationFailureAction: Enforce` (or `failureAction: Enforce` in newer releases). The default is `Audit`, which never denies. Write tests with `kyverno test` (a test file, the policy and sample resources). — done when the CLI test passes for allowed and denied resources.
7. **[Mandatory]** Run each implementation in isolation. Create three test namespaces: `policy-webhook`, `policy-vap` and `policy-kyverno`. Select each namespace with only one engine. Use the webhook `namespaceSelector`, the VAP binding `matchResources`, and the Kyverno `match`. Kyverno must be in `Enforce` mode, or the script never sees a denial. Write one script. It applies a table of test objects with `kubectl apply --dry-run=server` in each namespace. It then compares each result with the expected result. — done when the script passes for each namespace. Breaking one rule in one engine must fail only that namespace.
8. **[Optional]** Break the webhook on purpose (scale it to 0 with `failurePolicy: Fail`). Observe what happens to Pod creation. Fix it and write down the recovery steps. — done when you can recover without deleting the cluster.
9. **[Optional]** Measure the added latency of the webhook and of CEL for 200 Pod creations. Write the numbers in the comparison table.
10. **[Optional]** Try `MutatingAdmissionPolicy` on a test cluster with the feature enabled (check the feature stage in your version).

### Pitfalls and tips
- A webhook that intercepts its own Pods can lock the cluster: the webhook Pod cannot start because the webhook is down. Exclude the webhook namespace and `kube-system`. Keep `failurePolicy: Fail` only for rules where a failure must stop the change, and keep the webhook highly available in real clusters.
- The API server calls webhooks over HTTPS only and checks the certificate against the `caBundle`. The certificate must contain the Service DNS name (`<service>.<namespace>.svc`). Most "x509" errors come from a wrong name or a missing CA injection.
- A mutating webhook runs before validation, and objects can be mutated again (reinvocation). Write patches that are safe to apply twice.
- A Pod that a Deployment creates is denied at the ReplicaSet level. The error shows in the ReplicaSet events (`kubectl describe rs`), not in the `kubectl apply` output. Test with bare Pods or `--dry-run=server`, or look at the events.
- Never do slow work or call other systems inside a webhook. Admission time adds to every `kubectl apply`. Keep the timeout short.
- CEL is not a general language. It has no loops over unbounded data and no network access. This is a feature: the API server can bound its cost. If you need an external lookup, use a webhook or Kyverno.
- Start every new policy in `Warn` or `Audit` mode. Look at the results. Then switch to `Deny`. This is how real teams roll out policy without breaking deployments.
- Do not copy policy YAML you do not understand. Read each CEL expression, and test it with both a good and a bad object.

### Stretch goals
- Generate a policy report: list all existing objects that violate a rule (Kyverno background scan or `Audit` actions).
- Add a rule that needs data from another object (for example "the namespace has a cost-center label") and see which tool can express it.
- Enforce the Pod Security Standards (`restricted`) with the built-in Pod Security Admission labels, and compare them to your own rules.
- Verify image signatures at admission as in [Software supply-chain hardening](security.md#5-software-supply-chain-hardening).

---

## 3. GitOps mini-platform on a VPS

**Size:** L · **Difficulty:** ★★☆ · **Prerequisites:** Daily `kubectl` use. Basic Linux and SSH. Git. A domain name that you can point at the VPS (a few euros per year). A credit card for the VPS. Helpful: [Bash and Linux projects](bash-linux.md).

### Description
You build a small production-like platform on one cheap VPS. The cost is about 5 to 10 EUR per month. Everything is code in Git.

1. OpenTofu creates the server, the firewall and the DNS records at a provider that has an OpenTofu/Terraform provider (for example Hetzner with the `hcloud` provider; any similar provider works).
2. You install k3s, a lightweight Kubernetes distribution, with the official install script. You can later move this step into cloud-init.
3. A GitOps controller (Argo CD or Flux) installs everything else from a Git repository: ingress, cert-manager, your sample applications.
4. TLS certificates come from Let's Encrypt through cert-manager.
5. Secrets are stored in Git in encrypted form (SOPS with `age` if you use Flux, or Sealed Secrets).
6. The host is hardened and backed up.

This is the standard "platform" pattern. Teams use it in the cloud with managed Kubernetes. A VPS version teaches the same ideas for a few euros, and it gives you a personal platform for later projects.

### Why this project is worth it
- You learn infrastructure as code with a plan/apply cycle and state. You see why state is the most sensitive file of IaC.
- You learn GitOps: Git is the source of truth, a controller pulls and reconciles, and "kubectl apply by hand" becomes drift that the controller reverts. This is the same level-triggered idea as in [Kubernetes operator in Go](#1-kubernetes-operator-in-go).
- You learn the full path of a request: DNS, firewall, ingress, TLS, Service, Pod.
- You learn the operations work that is usually "someone else's job": SSH hardening, patching, backups, restore tests.
- You get a live, public, working system for your portfolio, and a place to run later projects.

### Suggested tech stack
- OpenTofu (the open-source fork of Terraform, with the same HCL language) — declarative infrastructure. OpenTofu supports state encryption. Terraform also works.
- A VPS provider with an API (for example Hetzner Cloud) — cheap and has a good provider.
- k3s — a certified Kubernetes distribution that runs on 2 vCPU and 2–4 GB RAM. It includes Traefik as the default ingress controller and a local-path storage class.
- Argo CD or Flux — the GitOps controller. Pick one. Flux has the `flux bootstrap` flow and works with plain Git. Argo CD has a web UI.
- cert-manager with Let's Encrypt — automatic certificates. Use the staging issuer while you test.
- Secrets in Git without plain text. With Flux, use SOPS + `age` (native decryption). With Argo CD, use Sealed Secrets, or add a SOPS plugin such as KSOPS (extra work).
- `ufw` or `nftables`, `fail2ban` (optional), `unattended-upgrades` (Debian/Ubuntu) — host hardening.
- `restic` and an S3-compatible bucket — backups of persistent volume data and key material. Back up k3s state only as an option (see step 8).

### Expected outcomes
- `tofu apply` creates a server, and `tofu destroy` removes it. You can rebuild the platform from Git and one secret key.
- A public app at `https://app.your-domain` with a valid certificate. Its manifests live in Git. A push to Git changes the running app within minutes, without `kubectl apply`.
- Encrypted secrets in the repository, and a way to rotate the key.
- A hardened host: SSH with keys only and no root login, a firewall that allows only the needed ports, automatic security updates.
- A backup that you restored at least once on a new server.
- At the end you can explain: what the IaC state holds and why you must protect it, what GitOps "drift" is, how the ACME HTTP-01 challenge works, how an Ingress routes to a Service, why a single-node cluster is not highly available, and what "restore test" means.

### Plan of actions
1. **[Mandatory]** Create the Git repository with two folders: `infra/` (OpenTofu) and `cluster/` (Kubernetes manifests). Create the provider API token as an environment variable. Never commit it. — done when `tofu init` and `tofu plan` work and no secret is in Git history.
2. **[Mandatory]** Write the OpenTofu code. Create an SSH key resource, a server (small, with a current Debian or Ubuntu LTS image), a firewall (ports 80 and 443 open to the whole Internet, because HTTP-01 needs port 80; SSH and 6443 only from your IP), and a DNS record (or create the record by hand at your registrar). Pass a cloud-init file that creates a non-root user and installs updates. — done when `tofu apply` gives a server that you can reach with `ssh` as the non-root user.
3. **[Mandatory]** Harden the host. Disable SSH password login and root login (`PasswordAuthentication no`, `PermitRootLogin no`). Enable automatic security updates. Enable the firewall on the host as a second layer. Allow the k3s pod and service networks: `ufw allow from 10.42.0.0/16` and `ufw allow from 10.43.0.0/16` (the k3s defaults). Without these rules, Pods cannot reach the API server. Test from the outside with `nmap` on your own server only. — done when only the planned ports are open and a password login attempt fails.
4. **[Mandatory]** Install k3s with the official install script (pin a version). This step is manual, so the cloud-init file from step 2 does not install k3s. Copy the kubeconfig to your Mac and replace the server address. Put the API server port behind the firewall rule. If you use a DNS name for the API server, start k3s with `--tls-san <name>`. Otherwise kubectl reports a certificate name mismatch. — done when `kubectl get nodes` works from your Mac and not from other IP addresses.
5. **[Mandatory]** Bootstrap the GitOps controller (Flux `bootstrap`, or install Argo CD and an "app of apps" application). Point it at the `cluster/` folder. Argo CD: set `syncPolicy.automated.selfHeal: true` (and `prune: true`). Flux: drift is corrected at the Kustomization `interval`; use a short interval or `flux reconcile kustomization <name>` to test. — done when a ConfigMap added in Git appears in the cluster, and a manual change of it is reverted.
6. **[Mandatory]** Add cert-manager and a `ClusterIssuer` for Let's Encrypt (staging first, then production). Deploy a sample app (for example a small web service of your own that stores records in a SQLite file on a PVC, or in one Postgres instance) with a Deployment, Service, Ingress and PersistentVolumeClaim. — done when `curl -v https://app.your-domain` shows a valid certificate and the app answers.
7. **[Mandatory]** Add secrets. With Flux, use SOPS with an `age` key (Kustomization `decryption.provider: sops` and a cluster Secret with the age key). With Argo CD, use Sealed Secrets, or add a SOPS plugin such as KSOPS (extra work). Deploy one secret through Git. — done when the secret is in Git only in encrypted form and the Pod can read it.
8. **[Mandatory]** Add backups with `restic` (a CronJob or a host timer). With GitOps, the cluster objects come back from Git, so the backup targets are the PV data (use a consistent copy: for SQLite, `sqlite3 .backup` or stop the app first) and the `age` or Sealed Secrets key. Back up k3s state only as an option. The default k3s datastore is SQLite in `/var/lib/rancher/k3s/server/db/`. Stop k3s before you copy it. With embedded etcd, use `k3s etcd-snapshot`. Keep the server token (`/var/lib/rancher/k3s/server/token`). Rebuild a second, temporary server from Git and restore the PV data. Create the age key Secret on the new server before Flux starts, or Flux cannot decrypt. With local-path storage, the new PVC gets a new directory (`/var/lib/rancher/k3s/storage/pvc-...`). Scale the app to 0, restore into the new directory with a Job or an init container, then scale the app up. — done when the new server, rebuilt from Git plus the restored PV data, shows the same records, and you wrote the restore steps in a `RESTORE.md`.
9. **[Optional]** Store the OpenTofu state in a remote backend with locking and encryption, or enable OpenTofu state encryption. — done when the state file in the bucket is not readable as plain text.
10. **[Optional]** Add a pull request workflow: a CI job runs `tofu fmt -check`, `tofu validate` and `tofu plan` and posts the plan. Add `kubeconform` or `kustomize build` checks for `cluster/`.

### Pitfalls and tips
- OpenTofu state contains secrets in plain text by default (tokens, passwords, private keys). Do not commit it. Use a remote backend or state encryption. Treat the state like a password file.
- Let's Encrypt has strict rate limits. Use the staging issuer until everything works. The HTTP-01 challenge needs port 80 open to the Internet and a correct DNS record.
- A host firewall can break the cluster. Pod-to-API traffic goes to the Service IP `10.43.0.1`, which becomes `<node-ip>:6443` and passes the host firewall. If the host firewall drops traffic from the Pod network, CoreDNS, Traefik, cert-manager and the GitOps controller fail with API timeouts. Allow `10.42.0.0/16` and `10.43.0.0/16`. The provider firewall stays the external layer.
- Lock yourself out carefully. A wrong firewall or SSH change on a remote server can cut your access. Keep a second SSH session open while you test. Most providers have a web console and a rescue mode for emergencies.
- The `age` private key (or the Sealed Secrets key) is the root of trust. If you lose it, you lose all secrets. Store a copy offline, for example in your password manager. Never commit it.
- A backup you did not restore is not a backup. The restore test in step 8 is the real deliverable of this project.
- Keep the scope small. One node, one app, one domain. Do not add a service mesh or a database operator in the MVP.
- Public servers get attacked within minutes. Update packages, expose the minimum, and read the auth log once. Only scan and test servers that you own.
- Cost control: set a billing alert at the provider, and destroy test servers with `tofu destroy`.

### Stretch goals
- Add Prometheus and Grafana to the cluster, then reuse the work from [OpenTelemetry observability stack with SLOs](#4-opentelemetry-observability-stack-with-slos).
- Add Kyverno or `ValidatingAdmissionPolicy` rules from [Admission control and policy as code](#2-admission-control-and-policy-as-code).
- Add a second node to learn what high availability needs (embedded etcd needs three server nodes).
- Add a private WireGuard network for the API server instead of an IP allowlist (see [networking projects](networking.md)).
- Add image signature checks on deploy ([Software supply-chain hardening](security.md#5-software-supply-chain-hardening)).

---

## 4. OpenTelemetry observability stack with SLOs

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Docker Compose on your Mac. Java and basic Go. Basic Prometheus and PromQL: read the [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md) and the [PromQL and Grafana tutorial](../promql-grafana-socratic-tutorial.md) first. Helpful: [JFR and GC tuning clinic](java.md#5-jfr-and-gc-tuning-clinic).

### Description
You build a complete observability stack for two small services that call each other: one in Java 25 and one in Go. The services use OpenTelemetry (OTel) for traces, metrics and logs. They send data in the OTLP format to an OpenTelemetry Collector. The Collector sends traces to Tempo, metrics to Prometheus and logs to Loki. Grafana shows everything and links the three signals together. On top of the data you define an SLO (for example "99.5% of requests succeed and 95% are faster than 300 ms over 30 days") and alerts based on the error budget burn rate.

This is the standard open-source stack in industry. The same design works with commercial back ends, because OTel and OTLP are vendor-neutral.

### Why this project is worth it
- You learn the three signals and how they connect: a metric shows that something is wrong, a trace shows where, a log shows why. You use trace IDs in logs and exemplars in metrics to jump between them.
- You learn context propagation (the W3C `traceparent` header). You see how a trace crosses a language and a network boundary, and what breaks it.
- You learn the Collector as a pipeline (receivers, processors, exporters). It is where sampling, batching, filtering and routing happen, outside your application.
- You learn SLOs and burn-rate alerting. This is how mature teams replace noisy "CPU is high" alerts with alerts about user impact.
- You can set up observability for a team and defend the design in an interview.

### Suggested tech stack
- Java 25 service (Spring Boot, or the JDK `HttpServer` for a minimal version) with the OpenTelemetry Java agent (`-javaagent:opentelemetry-javaagent.jar`) — automatic instrumentation of HTTP, JDBC and clients without code changes.
- Go service with the OpenTelemetry Go SDK and the `otelhttp` instrumentation — Go has no agent that works like the Java one, so you instrument by hand. This is a good lesson. (Zero-code eBPF-based instrumentation for Go exists but is still maturing; treat it as optional.)
- OpenTelemetry Collector (the "contrib" distribution) — it includes the `tail_sampling` processor and other components you need.
- Prometheus — metrics storage and alert rules. It can receive OTLP when started with the OTLP receiver enabled (`--web.enable-otlp-receiver`), or you can use `remote_write` or a Prometheus exporter in the Collector.
- Grafana Tempo (traces), Grafana Loki (logs; it accepts OTLP), Grafana (dashboards) — one coherent, open-source stack.
- Alertmanager (optional) — routes alerts.
- Optional: Sloth or Pyrra — generate SLO recording rules and alerts from a short spec.
- k6 or `hey` / `oha` — load generator that creates normal traffic, errors and slow requests.
- Docker Compose — runs everything on a laptop. Check that your Docker setup has enough memory (about 4–6 GB).

### Expected outcomes
- Two services with end-to-end traces: one trace shows the Java span and the Go child span.
- A Collector with at least two pipelines (traces, metrics) and a documented configuration.
- A Grafana RED dashboard (Rate, Errors, Duration) per service, built from metrics, with a link from a trace to its logs (and, optionally, from a latency spike through an exemplar to a trace).
- Optional: tail sampling that keeps all error traces and slow traces and a small share of the rest. You measure how much data it saves.
- An SLO with an error-budget burn-rate alert, and a fault injection test that triggers it.
- At the end you can explain: the difference between metrics, logs and traces and when to use each, what a span, trace ID and baggage are, how `traceparent` propagation works, why head sampling is cheap but blind and tail sampling is smart but needs all spans of a trace on one Collector, why histograms are needed for latency SLOs, what high cardinality does to Prometheus, and how a multiwindow burn-rate alert works.

### Plan of actions
1. **[Mandatory]** Write the two services. The Java service has an endpoint `/order` that calls the Go service `/price` over HTTP and sometimes fails or sleeps (controlled by a query parameter or an environment variable). The Go service answers `/price` and has the same fault switches. — done when `curl` shows success, error and slow responses on demand.
2. **[Mandatory]** Write a Compose file with the Collector, Prometheus, Tempo, Loki and Grafana. Use pinned image versions. Configure Grafana data sources from files (provisioning). — done when all containers are healthy and the Grafana data sources show "OK".
3. **[Mandatory]** Instrument the Java service with the OTel Java agent. Set `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_SERVICE_NAME` and `OTEL_RESOURCE_ATTRIBUTES`. Instrument the Go service with the SDK: trace provider, metric provider, OTLP exporter and `otelhttp.NewHandler`. Use `otelhttp.NewTransport` for outgoing calls. — done when one request produces one trace in Tempo with spans from both services.
4. **[Mandatory]** Configure the Collector: an OTLP receiver, the `memory_limiter` and `batch` processors, and exporters for traces, metrics and logs. Add the `resource` attributes you need. (Recent Collector releases move batching to the exporters. Check the current recommendation for the `batch` processor.) — done when all three signals arrive at their back ends.
5. **[Mandatory]** Connect the signals. Put the trace ID in the application logs (the Java agent can add it to the logging MDC; in Go add it to your structured logger by hand). Send Go logs to Loki with the `otelslog` bridge (OTel Go logs SDK), or write JSON to stdout and collect it with the Collector `filelog` receiver. In Grafana, configure Tempo "trace to logs" and a Loki derived field for the trace ID. — done when you can click from a log line to its trace. **[Optional]** Exemplars: start Prometheus with `--enable-feature=exemplar-storage` and enable exemplars for the latency histogram — done when you can click from a slow-request point on the graph to a trace.
6. **[Mandatory]** Build the RED dashboard with PromQL: request rate, error ratio and latency quantiles from histogram buckets with `histogram_quantile`. Use the span metrics from the Collector (`spanmetrics` connector) or the HTTP server metrics from the instrumentation. — done when the dashboard reacts within about a minute to the load generator in all three modes.
7. **[Mandatory]** Define the SLO and write alert rules. Use multiwindow, multi-burn-rate alerts as in the Google SRE Workbook: for example burn rate 14.4 over 1 h with a 5 min short window (fast burn, page) and burn rate 6 over 6 h with a 30 min short window (slow burn). Write recording rules for the error ratio over each window. — done when `promtool check rules` passes and an injected 10-minute error burst fires the fast-burn alert in Prometheus.
8. **[Optional]** Add tail sampling in the Collector with the `tail_sampling` processor: keep traces with errors, keep traces slower than a threshold, and keep a small percentage of the rest. — done when the trace count in Tempo drops sharply under normal load, and every error trace is still present.
9. **[Optional]** Add a second Collector layer: agents with the `loadbalancing` exporter (routing by trace ID) in front of a Collector that does tail sampling. — done when traces stay complete with two tail-sampling instances.
10. **[Optional]** Generate the SLO rules with Sloth or Pyrra and compare them to your hand-written rules. Add a Grafana panel for "error budget remaining".

### Pitfalls and tips
- If you add tail sampling, compute `spanmetrics` before sampling, in a separate pipeline. Otherwise the RED and SLO metrics count only the sampled traces and become skewed.
- Tail sampling needs all spans of a trace in one Collector instance. If spans of one trace arrive at different instances, each instance decides alone and traces break. This is why a load-balancing layer keyed by trace ID exists. Also, tail sampling waits for `decision_wait`, which uses memory.
- High-cardinality labels destroy Prometheus. Never use user IDs, full URLs or trace IDs as metric labels. Use the route template (`/order/{id}`), not the real path. Trace IDs belong in exemplars and logs only.
- Latency SLOs need histograms, not averages. Choose bucket boundaries that include your SLO threshold (for example 0.3 s). Without a bucket at the threshold, the "requests faster than 300 ms" ratio is only an estimate.
- Propagation breaks silently. A proxy, a message queue or a hand-written HTTP client that does not copy `traceparent` creates two separate traces. Check the trace graph, not only that "a trace exists".
- A burn-rate alert has two windows on purpose. The long window avoids noise from short spikes. The short window makes the alert stop quickly after recovery. Explain this in your own words in the README.
- Environment and semantic-convention names change between OTel versions (for example HTTP attribute names). Pin versions of the agent, SDK, Collector and Grafana, and check the dashboards after each upgrade. Some OTel signals and components are still marked experimental or beta in their docs. Check the stability level of each component before you use it.
- Do not log personal data into logs and traces. Add a Collector processor that removes or hashes sensitive attributes, and test it.

### Stretch goals
- Add a Kafka or database hop and make context propagation work through it (see [Transactional outbox with Debezium CDC](kafka-distributed.md#1-transactional-outbox-with-debezium-cdc)).
- Compare the Java agent overhead with and without the agent using a load test. Use JFR to see where the time goes ([JFR and GC tuning clinic](java.md#5-jfr-and-gc-tuning-clinic)).
- Add Prometheus metrics and tracing to your Go load balancer ([L7 reverse proxy](go.md#3-l7-reverse-proxy-and-load-balancer)).
- Move the stack into Kubernetes with the OpenTelemetry Operator or Helm charts on the platform from [GitOps mini-platform on a VPS](#3-gitops-mini-platform-on-a-vps).
- Add continuous profiling (for example Grafana Pyroscope) as the fourth signal.
