# AWS EKS Zero-Downtime Frontend

> ### Zero-Downtime at Scale on AWS
> **AI-Driven GitOps with ArgoCD and Amazon EKS**
>
> 🎤 **Speaker:** Arif Hossen
> 📅 **AWS Community Day Bangladesh 2026** · 12 December · IUB, Dhaka
>
> This repository backs a live talk and demonstration — pushing a change here triggers a real canary rollout on Amazon EKS, on stage, with zero dropped requests.

Static landing page for the **AWS Community Day 2026** talk — *"Zero-Downtime at Scale on AWS: AI-Driven GitOps with ArgoCD and Amazon EKS."*

The app itself is deliberately tiny: a single `index.html` served by nginx. The interesting part is the delivery path. Every push to `eks_demo` builds a container, pushes it to Amazon ECR, and bumps the image tag in a separate GitOps manifest repo. ArgoCD then hands the new image to an **Argo Rollouts canary** that shifts traffic gradually and is gated by automated Prometheus analysis — so a bad build never takes 100% of traffic. The `Deployment Update Block: Vn` line on the page is the live proof: bump it, push, and watch the number change in the cluster without a single dropped request.

## Reference repos

The demo spans three repos:

| Repo | Purpose |
|---|---|
| [aws-eks-zero-downtime-infra](https://github.com/arifhossen/aws-eks-zero-downtime-infra) | Infrastructure — the EKS cluster, networking, ECR, and IAM/OIDC. |
| [aws-eks-zero-downtime-gitops](https://github.com/arifhossen/aws-eks-zero-downtime-gitops) | GitOps manifests — ArgoCD apps, the Argo Rollouts canary, and the monitoring stack. |
| [aws-eks-zero-downtime-frontend](https://github.com/arifhossen/aws-eks-zero-downtime-frontend) | This repo — the frontend source and CI pipeline. |

## Contents

| File | Purpose |
|---|---|
| `index.html` | The page. Plain HTML + inline CSS, no build step, no JS, no CDN. |
| `Dockerfile` | Copies `index.html` into an nginx Alpine image. |
| `.github/workflows/deploy.yml` | CI: build → push to ECR → bump GitOps manifest. |

## How deployment works

```
git push eks_demo
      │
      ▼
GitHub Actions (deploy.yml)
  1. Assume AWS role via OIDC (no stored keys)
  2. docker build → push to ECR            (tag = commit SHA)
  3. kustomize edit set image              (in the GitOps repo)
      │
      ▼
aws-eks-zero-downtime-gitops  (manifest repo, branch: eks_demo)
  apps/frontend/overlays/demo/kustomization.yaml  →  newTag bumped
      │
      ▼
ArgoCD  (auto-sync)
      │
      ▼
Argo Rollouts canary on Amazon EKS:
  setWeight 50%  →  pause 90s + Prometheus analysis  →  setWeight 100%
      │
      ▼
zero downtime  (bad build fails analysis and never reaches 100%)
```

This repo holds **source + CI only**. The Kubernetes manifests live in the GitOps repo
[`aws-eks-zero-downtime-gitops`](https://github.com/arifhossen/aws-eks-zero-downtime-gitops) and are reconciled by ArgoCD — the CI here never talks to the cluster directly. The CI's single write to that repo is `kustomize edit set image` against `apps/frontend/overlays/demo/kustomization.yaml`.

### What lives in the GitOps repo

- **App-of-apps** — a `root` ArgoCD Application recurses `argocd/demo/` and manages every other app (frontend, AWS Load Balancer Controller, metrics-server, and the monitoring stack).
- **Frontend rollout** — `apps/frontend/` (base + `demo` overlay): an Argo Rollouts `Rollout` wrapping the Deployment, plus `Service`, ALB `Ingress`, `HPA`, `PodDisruptionBudget`, and `ConfigMap`.
- **Canary analysis** — an `AnalysisTemplate` (`frontend-canary-health`) that queries Prometheus during the pause step: canary pods must be ready and report zero container restarts, or the rollout aborts.
- **Observability** — kube-prometheus-stack, Loki, Promtail, Tempo, and Grafana dashboards, all deployed as ArgoCD apps.

### Environment mapping

The `eks_demo` branch resolves to:

| Setting | Value |
|---|---|
| AWS region | `ap-southeast-1` |
| ECR repo | `frontend_eks_ecr_repo_demo` |
| Kustomize overlay | `demo` |
| Manifest branch | `eks_demo` |
| OIDC role | `awscd-gha-ecr-demo` |

### Required configuration

- **Repository secret** `AWSCD_GITOPS_MANIFEST_WRITER_TOKEN` — a token with push access to the GitOps manifest repo.
- **IAM OIDC role** `awscd-gha-ecr-demo` trusting GitHub Actions (ECR push permissions).

## Run locally

Open the file directly — no server needed:

```bash
open index.html        # macOS
```

Or build and run the exact container that ships to EKS:

```bash
docker build -t zdt-frontend .
docker run --rm -p 8080:80 zdt-frontend
# http://localhost:8080
```

## Making a change

1. Edit `index.html` (e.g. bump the `Deployment Update Block: Vn` value).
2. Commit and push to `eks_demo`.
3. CI builds and pushes a new image, then bumps the tag in the GitOps overlay.
4. ArgoCD syncs; Argo Rollouts shifts 50% of traffic, pauses 90s while Prometheus analysis checks the canary, then completes to 100% — the page updates live with no dropped requests.
