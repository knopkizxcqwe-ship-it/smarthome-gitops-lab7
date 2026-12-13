# SmartHome GitOps Lab 7

GitHub Actions tests the readings service, publishes its Docker image to GHCR
with the application commit SHA, and commits the image tag to
`infra/deployment.yaml`. Argo CD tracks the `infra/` directory on `main`.

- `app/` contains the HTTP service, Dockerfile, and tests.
- `infra/` contains the Kubernetes Deployment and Service.
- `demo-infra/` is the isolated Argo CD demo for the first sync.

Variant 14 uses namespace `gitops14`, port `8094`, and two replicas.
OpenTofu manages that namespace and the ConfigMap in the submission repository.
