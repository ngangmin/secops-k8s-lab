# NIST 800-53 Control Mapping
## SecOps K8s Lab — DoD-Aligned Platform Engineering Portfolio

This document maps project components to NIST SP 800-53 Rev 5 security controls.
Format follows standard System Security Plan (SSP) control implementation descriptions.

---

## How to Read This Document

- **Implemented**: Control is fully implemented and verifiable in the repository
- **Partial**: Control is addressed but some aspects require runtime configuration
- **N/A**: Control is not applicable to this system boundary (with justification)

Residual risk noted for Partial controls. Links point to implementing files.

---

## Access Control (AC)

### AC-2 — Account Management
**Implementation:** IAM personas (developer, ops, auditor, security-officer) defined as separate roles with least-privilege policies. MFA required on all role assumptions via IAM condition. No shared credentials.
**Component:** [`terraform/modules/iam/main.tf`](terraform/modules/iam/main.tf)
**Status:** ✅ Implemented
**Evidence:** Four distinct IAM roles with explicit deny statements on unauthorized actions. All policies use specific resource ARNs — no wildcard resources.

---

### AC-4 — Information Flow Enforcement
**Implementation:** Kubernetes NetworkPolicies enforce zero-trust pod-to-pod communication. Default-deny-all applied to all namespaces; traffic explicitly allowed per service pair.
**Component:** [`kubernetes/network-policies/network-policies.yaml`](kubernetes/network-policies/network-policies.yaml)
**Status:** ✅ Implemented
**Evidence:** Five NetworkPolicy resources — one default-deny per namespace, explicit allows for ingress controller, DNS, Prometheus scraping, and Vault agent egress only.

---

### AC-6 — Least Privilege
**Implementation:** (1) IAM roles scoped to minimum required actions. (2) Kubernetes RBAC ClusterRoles mapped to personas. (3) Containers run as non-root (UID 65532 in distroless). (4) OPA enforces runAsNonRoot on admission.
**Component:** [`terraform/modules/iam/`](terraform/modules/iam/), [`kubernetes/rbac/`](kubernetes/rbac/), [`kubernetes/gatekeeper/`](kubernetes/gatekeeper/)
**Status:** ✅ Implemented
**Residual Risk:** None identified.

---

### AC-17 — Remote Access
**Implementation:** EKS API server endpoint access restricted to VPC CIDR only (no public endpoint). kubectl access requires AWS SSO + MFA → role assumption → kubeconfig generation.
**Component:** [`terraform/modules/eks/main.tf`](terraform/modules/eks/main.tf)
**Status:** ✅ Implemented

---

## Audit and Accountability (AU)

### AU-2 — Event Logging
**Implementation:** (1) AWS CloudTrail enabled for all API calls. (2) VPC flow logs capture all network traffic. (3) Kubernetes API server audit policy logs RequestResponse for sensitive resources.
**Component:** [`terraform/modules/vpc/main.tf`](terraform/modules/vpc/main.tf) — `aws_flow_log` resource
**Status:** ✅ Implemented
**Evidence:** CloudTrail delivers to S3 with Object Lock; VPC flow logs ship to CloudWatch Log Group with 365-day retention.

---

### AU-9 — Protection of Audit Information
**Implementation:** Audit logs stored in dedicated S3 bucket with: (1) Object Lock (WORM — Write Once Read Many), (2) MFA delete required, (3) SSE-KMS encryption, (4) bucket policy denying s3:DeleteObject for all principals including root.
**Component:** [`terraform/shared-services/`](terraform/shared-services/)
**Status:** ✅ Implemented
**Evidence:** S3 Object Lock prevents log tampering. Ops persona IAM policy includes explicit DENY on CloudTrail StopLogging and S3 DeleteObject for audit buckets.

---

### AU-11 — Audit Record Retention
**Implementation:** CloudWatch Log Groups configured with 365-day retention. S3 audit logs retained indefinitely via Object Lock with 3-year governance retention period.
**Component:** [`terraform/modules/vpc/main.tf`](terraform/modules/vpc/main.tf) — `aws_cloudwatch_log_group` resource
**Status:** ✅ Implemented

---

### AU-12 — Audit Record Generation
**Implementation:** Prometheus AlertManager generates alerts on: failed compliance gates, privileged pod admission attempts, image policy violations, and anomalous network flows.
**Component:** [`observability/prometheus/`](observability/prometheus/)
**Status:** ✅ Implemented

---

## Configuration Management (CM)

### CM-2 — Baseline Configuration
**Implementation:** All infrastructure defined as Terraform IaC. All Kubernetes resources defined in YAML manifests. No manual configuration — all changes tracked in Git.
**Component:** All Terraform modules and Kubernetes manifests
**Status:** ✅ Implemented
**Evidence:** Terraform state backend enforces drift detection. Any manual change is detected on next `terraform plan`.

---

### CM-7 — Least Functionality
**Implementation:** (1) OPA/Gatekeeper denies unapproved container images at admission. (2) Distroless base images remove shell, package manager, and unnecessary system binaries. (3) NetworkPolicies block all unneeded service-to-service communication.
**Component:** [`kubernetes/gatekeeper/templates/constraints.yaml`](kubernetes/gatekeeper/templates/constraints.yaml), [`helm-charts/sample-app/Dockerfile`](helm-charts/sample-app/Dockerfile)
**Status:** ✅ Implemented

---

### CM-8 — System Component Inventory
**Implementation:** SBOM (Software Bill of Materials) generated per image build using Syft in SPDX-JSON format. Stored as pipeline artifact for 90 days. Enables rapid CVE impact assessment.
**Component:** [`.gitlab-ci.yml`](.gitlab-ci.yml) — `scan:sbom` job
**Status:** ✅ Implemented

---

## Identification and Authentication (IA)

### IA-5 — Authenticator Management
**Implementation:** (1) Zero secrets in environment variables or code — enforced by Gitleaks in pipeline. (2) All secrets managed via HashiCorp Vault with dynamic secret leases. (3) Container images authenticated via cosign signatures verified at deploy time.
**Component:** [`.gitlab-ci.yml`](.gitlab-ci.yml) — `scan:secrets` and `deploy:sign-image` jobs
**Status:** ✅ Implemented
**Evidence:** Pipeline fails if Gitleaks detects any credential pattern. cosign verifies image signature before Helm deploy proceeds.

---

## Risk Assessment (RA)

### RA-5 — Vulnerability Monitoring and Scanning
**Implementation:** Trivy scans every container image on every pipeline run. CRITICAL and HIGH severity CVEs fail the pipeline gate (exit code 1). SARIF report published as pipeline artifact. SBOM generated alongside scan results.
**Component:** [`.gitlab-ci.yml`](.gitlab-ci.yml) — `scan:container` job, [`pipeline/trivy-config/`](pipeline/trivy-config/)
**Status:** ✅ Implemented
**Evidence:** Pipeline artifact includes `trivy-results.sarif` and `sbom.spdx.json` per build.

---

## System and Communications Protection (SC)

### SC-7 — Boundary Protection
**Implementation:** VPC endpoints route all AWS service traffic (S3, KMS, Secrets Manager) within the VPC — no traffic traverses public internet. Security groups restrict VPC endpoint access to HTTPS from VPC CIDR only.
**Component:** [`terraform/modules/vpc/main.tf`](terraform/modules/vpc/main.tf) — `aws_vpc_endpoint` resources
**Status:** ✅ Implemented

---

### SC-28 — Protection of Information at Rest
**Implementation:** (1) etcd encrypted at rest using AES-CBC with KMS-managed keys. (2) All EBS volumes KMS-encrypted. (3) S3 buckets enforce SSE-KMS. (4) AWS KMS CMK with automatic rotation enabled.
**Component:** [`terraform/modules/eks/main.tf`](terraform/modules/eks/main.tf), [`terraform/shared-services/`](terraform/shared-services/)
**Status:** ✅ Implemented

---

### SC-39 — Process Isolation
**Implementation:** Containers denied hostPath volume mounts (OPA). Pod Security Admission enforces `restricted` profile in prod namespace — prevents hostPID, hostIPC, hostNetwork.
**Component:** [`kubernetes/gatekeeper/templates/constraints.yaml`](kubernetes/gatekeeper/templates/constraints.yaml), [`kubernetes/namespaces/namespaces.yaml`](kubernetes/namespaces/namespaces.yaml)
**Status:** ✅ Implemented

---

## System and Information Integrity (SI)

### SI-2 — Flaw Remediation
**Implementation:** DISA STIG profiles run as InSpec pipeline gate on every build. OpenSCAP XCCDF evaluation generates compliance report as artifact. Pipeline fails if InSpec reports any FAILED controls.
**Component:** [`.gitlab-ci.yml`](.gitlab-ci.yml) — `stig:inspec` and `stig:openscap` jobs, [`pipeline/inspec-profiles/`](pipeline/inspec-profiles/)
**Status:** ✅ Implemented

---

### SI-3 — Malicious Code Protection
**Implementation:** Iron Bank-pattern container images: (1) distroless base with no shell/package manager, (2) multi-stage builds ensure no build tools in final image, (3) Trivy scans for known malicious packages, (4) cosign signatures verify image provenance.
**Component:** [`helm-charts/sample-app/Dockerfile`](helm-charts/sample-app/Dockerfile), [`.gitlab-ci.yml`](.gitlab-ci.yml)
**Status:** ✅ Implemented

---

## Summary Table

| Control | Family | Status | Primary Component |
|---|---|---|---|
| AC-2 | Access Control | ✅ | `terraform/modules/iam/` |
| AC-4 | Access Control | ✅ | `kubernetes/network-policies/` |
| AC-6 | Access Control | ✅ | IAM + RBAC + OPA |
| AC-17 | Access Control | ✅ | `terraform/modules/eks/` |
| AU-2 | Audit | ✅ | CloudTrail + VPC Flow Logs |
| AU-9 | Audit | ✅ | S3 Object Lock + KMS |
| AU-11 | Audit | ✅ | CloudWatch Log Groups |
| AU-12 | Audit | ✅ | `observability/prometheus/` |
| CM-2 | Config Mgmt | ✅ | All IaC manifests |
| CM-7 | Config Mgmt | ✅ | OPA + Distroless + NetworkPolicy |
| CM-8 | Config Mgmt | ✅ | Syft SBOM in pipeline |
| IA-5 | Identity | ✅ | Vault + cosign + Gitleaks |
| RA-5 | Risk Assessment | ✅ | Trivy in pipeline |
| SC-7 | System & Comm | ✅ | VPC Endpoints |
| SC-28 | System & Comm | ✅ | KMS + etcd encryption |
| SC-39 | System & Comm | ✅ | OPA + Pod Security Admission |
| SI-2 | System Integrity | ✅ | InSpec + OpenSCAP pipeline gates |
| SI-3 | System Integrity | ✅ | Iron Bank Dockerfile + cosign |

---

*This document is a portfolio artifact demonstrating familiarity with DoD RMF processes and NIST 800-53 control implementation. It is not an official government authorization document.*
