# SecOps K8s Lab — DoD-Aligned Platform Engineering Portfolio

![License](https://img.shields.io/badge/license-MIT-blue)
![Kubernetes](https://img.shields.io/badge/kubernetes-1.29-326CE5?logo=kubernetes&logoColor=white)
![Terraform](https://img.shields.io/badge/terraform-1.7-7B42BC?logo=terraform&logoColor=white)
![NIST 800-53](https://img.shields.io/badge/NIST-800--53-green)
![RMF](https://img.shields.io/badge/DoD-RMF%20Aligned-blue)
![STIG](https://img.shields.io/badge/DISA-STIG%20Gated-red)

A hardened, compliance-aware Kubernetes platform mirroring **DoD Platform One** and **Cloud One** production patterns. Built to demonstrate IL4-aligned cloud infrastructure, STIG-gated DevSecOps pipelines, and NIST 800-53 control implementation for cleared DoD cloud/platform engineering roles.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                    AWS (GovCloud-sim)                   │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────┐  │
│  │  Public  │  │ Private  │  │      Isolated         │  │
│  │  Subnet  │  │  Subnet  │  │  (etcd / secrets)     │  │
│  └──────────┘  └──────────┘  └──────────────────────┘  │
│                                                         │
│  ┌─────────────────────────────────────────────────┐    │
│  │            EKS Cluster (Hardened)               │    │
│  │  ┌──────────┐ ┌──────────┐ ┌────────────────┐  │    │
│  │  │   dev    │ │ staging  │ │      prod       │  │    │
│  │  │namespace │ │namespace │ │   namespace     │  │    │
│  │  └──────────┘ └──────────┘ └────────────────┘  │    │
│  │  ┌──────────────────────────────────────────┐   │    │
│  │  │  monitoring ns  │  security ns            │   │    │
│  │  └──────────────────────────────────────────┘   │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  CloudTrail ── S3 (Object Lock) ── KMS ── CloudWatch    │
└─────────────────────────────────────────────────────────┘
        │
        ▼
┌──────────────────────────────────────────┐
│         DevSecOps Pipeline               │
│  lint → scan → test → stig → deploy     │
│  (Trivy | InSpec | OpenSCAP | cosign)   │
└──────────────────────────────────────────┘
        │
        ▼
┌──────────────────────────────────────────┐
│         Observability Stack              │
│  Prometheus + Grafana + OpenSearch       │
└──────────────────────────────────────────┘
```

---

## Repository Structure

```
secops-k8s-lab/
├── terraform/
│   ├── modules/
│   │   ├── vpc/          # VPC, subnets, flow logs
│   │   ├── iam/          # Persona roles, least-privilege policies
│   │   └── eks/          # Cluster provisioning
│   ├── environments/
│   │   ├── dev/
│   │   ├── staging/
│   │   └── prod/
│   └── shared-services/  # Logging, KMS, CloudTrail outputs
├── kubernetes/
│   ├── namespaces/       # dev, staging, prod, monitoring, security
│   ├── rbac/             # ClusterRoles, RoleBindings per persona
│   ├── network-policies/ # deny-all base + explicit allow rules
│   ├── pod-security/     # PodSecurity admission configs
│   └── gatekeeper/       # OPA constraint templates + constraints
├── helm-charts/
│   ├── sample-app/
│   ├── logging-sidecar/
│   └── policy-enforcer/
├── pipeline/
│   ├── inspec-profiles/  # STIG compliance checks
│   ├── trivy-config/     # Scanner thresholds
│   └── sbom/             # SBOM generation configs
├── observability/
│   ├── prometheus/       # Scrape configs, alerting rules
│   ├── grafana/          # Dashboards as JSON
│   └── opensearch/       # Index templates, ILM policies
└── compliance/
    ├── nist-800-53-control-mapping.md
    ├── ssp-outline.md
    └── poam-template.md
```

---

## Technology Stack

| Layer | Tools |
|---|---|
| Infrastructure (IaC) | Terraform, AWS VPC, IAM, KMS, CloudTrail, S3 |
| Platform | Kubernetes 1.29, Helm, OPA/Gatekeeper, NetworkPolicy |
| DevSecOps Pipeline | GitLab CI, Trivy, InSpec, OpenSCAP, cosign, Syft |
| Secrets Management | HashiCorp Vault, AWS Secrets Manager |
| Observability | Prometheus, Grafana, OpenSearch, Fluentbit, AlertManager |
| Compliance | NIST 800-53, DISA STIGs, RMF artifacts |

---

## NIST 800-53 Control Mapping

> Full mapping in [`compliance/nist-800-53-control-mapping.md`](./compliance/nist-800-53-control-mapping.md)

| Control | Family | Implementation | Component | Status |
|---|---|---|---|---|
| AC-2 | Access Control | IAM personas with least-privilege; RBAC per namespace | `terraform/modules/iam/`, K8s ClusterRoles | ✅ Implemented |
| AC-4 | Access Control | Zero-trust network policies: deny-all default | `kubernetes/network-policies/` | ✅ Implemented |
| AU-2 | Audit | API server audit logging, VPC flow logs, CloudTrail | CloudTrail, K8s audit policy | ✅ Implemented |
| AU-9 | Audit | Audit logs in S3 with MFA delete and Object Lock | S3 Object Lock, KMS | ✅ Implemented |
| CM-7 | Config Mgmt | OPA denies unapproved container images at admission | `kubernetes/gatekeeper/` | ✅ Implemented |
| IA-5 | Identity | Secrets via Vault; image identity via cosign | HashiCorp Vault, cosign | ✅ Implemented |
| RA-5 | Risk Assessment | Trivy scans every build; CRITICAL CVEs fail gate; SBOM generated | `pipeline/`, GitLab CI | ✅ Implemented |
| SC-28 | System & Comm | etcd encrypted at rest; EBS KMS-encrypted; S3 SSE-KMS | KMS, etcd config | ✅ Implemented |
| SI-2 | System Integrity | InSpec STIG profiles run as pipeline gate; OpenSCAP reports | `pipeline/inspec-profiles/` | ✅ Implemented |
| SI-3 | System Integrity | Iron Bank-pattern images: hardened, scanned, signed | cosign, Trivy, Dockerfile | ✅ Implemented |

---

## Getting Started

### Prerequisites

- AWS CLI configured
- Terraform >= 1.7
- kubectl >= 1.29
- Helm >= 3.14
- kind or k3d (for local development)

### Local Development (Free — No AWS Required)

```bash
# Clone the repo
git clone https://github.com/YOUR_USERNAME/secops-k8s-lab.git
cd secops-k8s-lab

# Spin up a local cluster
kind create cluster --name secops-lab

# Apply namespace segmentation
kubectl apply -f kubernetes/namespaces/

# Apply RBAC
kubectl apply -f kubernetes/rbac/

# Apply network policies (zero-trust)
kubectl apply -f kubernetes/network-policies/

# Install OPA/Gatekeeper
helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
helm install gatekeeper gatekeeper/gatekeeper -n gatekeeper-system --create-namespace

# Apply OPA constraints
kubectl apply -f kubernetes/gatekeeper/templates/
kubectl apply -f kubernetes/gatekeeper/constraints/

# Deploy sample app via Helm
helm install sample-app helm-charts/sample-app/ -n dev
```

### AWS Deployment

```bash
# Initialize Terraform (dev environment)
cd terraform/environments/dev
terraform init
terraform plan
terraform apply

# Configure kubectl for EKS
aws eks update-kubeconfig --region us-east-1 --name secops-lab-dev
```

---

## DoD Alignment Notes

This project simulates AWS GovCloud IL4 constraints using standard AWS with enforced controls:

- **Region restriction:** `us-east-1` / `us-west-2` only (SCP enforced)
- **VPC endpoints:** All AWS service traffic stays off public internet
- **IMDSv2 required:** IMDSv1 blocked on all nodes
- **Encryption in transit:** TLS 1.2+ enforced; HTTP denied
- **Data classification tags:** All resources tagged `classification: CUI`

---

## Lessons Learned

- OPA/Gatekeeper constraint templates must be applied before constraints — order matters
- etcd encryption requires cluster restart; plan for this in production migrations
- InSpec STIG profiles for RHEL need adjustment for container-native environments
- cosign keyless signing (Sigstore) works better in CI than key-based for automation

---

## Author

**Anthony Ngu Ngangmi**
Cloud/DevOps Engineer | USAF Reserves | MS AI Candidate (UPenn)
AWS Solutions Architect Associate | HashiCorp Terraform Associate | CompTIA Security+
Active Secret Clearance

---

## License

MIT
