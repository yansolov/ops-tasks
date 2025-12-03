# Cloud Infrastructure Architecture for Innovate Inc.

> This document provides a recommended cloud architecture for Innovate Inc., a startup deploying a web application built with Flask (backend), React (frontend), and PostgreSQL. The proposed solution emphasizes scalability, security, operational excellence, and cost efficiency.

---

## **1. Cloud Environment Structure (Accounts / Projects)**

### **Recommended Account / Project Structure**

1. **Organization / Shared Services Account**

   * Purpose: central IAM, audit logging, DNS, container registry, CI/CD runners, shared monitoring/logging services.
   * Billing: centralized invoicing with tags/labels for cost allocation.

2. **Production Account**

   * Purpose: production-grade Kubernetes cluster, PostgreSQL database, load balancers, monitoring.
   * Isolation: strict RBAC, firewall rules, audit trails.

3. **Non‑Production Account (Staging + Development)**

   * Purpose: testing, QA, development environments.
   * More flexible access, but still isolated from production.

4. **Optional: Sandbox**

   * For experiments, prototypes, and temporary workloads.

### **Benefits**

* Strong isolation between prod and non‑prod.
* Reduced blast radius in case of compromise.
* Clear separation of billing and access control.
* Scalable structure as the company grows.

---

## **2. Network Architecture (VPC)**

### **VPC Design**

* A separate **VPC per environment** (prod, non‑prod).
* Each VPC spans **at least three Availability Zones** for HA.
* Subnets:

  * **Public subnets** — load balancers, NAT gateways.
  * **Private subnets** — Kubernetes nodes, PostgreSQL database.

### **Network Components**

* **Internet Gateway** (public egress for LB).
* **NAT Gateway(s)** for private subnets.
* **VPC Endpoints** (AWS) / **Private Service Connect** (GCP) for S3/GCS and registry access without internet.
* **Load Balancer:** AWS ALB/NLB or GCP Global Load Balancer.

### **Network Security**

* **Security Groups / Firewall Rules:** deny-by-default, only explicit traffic between app tiers.
* **Network ACLs:** optional additional layer.
* **Bastion Host or SSM Session Manager (AWS)** for secure administrative access.
* **WAF** in front of the load balancer.
* **CDN** (CloudFront / Cloud CDN) for caching and DDoS layer.

---

## **3. Compute Platform — Managed Kubernetes**

### **Recommended Service**

* **AWS:** Amazon EKS.
* **GCP:** Google Kubernetes Engine (GKE).

Both provide:

* Managed control plane.
* Automatic node scaling.
* Fully integrated IAM.

### **Cluster Strategy**

* One cluster per environment: `prod`, `non-prod`.
* Namespaces for separation: `frontend`, `backend`, `platform`, `monitoring`.
* Strict RBAC and NetworkPolicies between namespaces.

### **Node Groups & Scaling**

* **Managed node groups** with mixed instance sizes.
* Instance types:

  * Small/medium general-purpose nodes.
  * Optional spot node group for non-critical workloads.
* **Cluster Autoscaler** for node scaling.
* **Horizontal Pod Autoscaler (HPA)** for application scaling.

### **Kubernetes Security**

* **Private cluster** (control plane not exposed to the internet).
* **IAM Roles for Service Accounts (IRSA)** or GCP Workload Identity.
* **Pod Security Standards** (restricted level).
* **OPA/Gatekeeper** for policy enforcement.
* **Image scanning** in CI pipeline.

### **Containerization & Deployment**

* Images built via **BuildKit / Kaniko / Cloud Build / CodeBuild**.
* Stored in **ECR (AWS)** or **Artifact Registry (GCP)**.
* GitOps deployment: GitHub Actions / GitLab CI → build → scan (Trivy) → push to ECR → Argo CD sync.
* Immutable production deployments using image digests.

---

## **4. PostgreSQL Database**

### **Recommended Service**

* **AWS:** Amazon RDS for PostgreSQL (preferred), Aurora PostgreSQL for high throughput.
* **GCP:** Cloud SQL for PostgreSQL.

### **High Availability**

* Multi-AZ deployment.
* Automatic failover.
* Read replicas for scaling reads.

### **Backups & Disaster Recovery**

* Automatic daily backups.
* Point-In-Time Recovery (PITR) using WAL logs.
* Cross-region backup copies.
* Scheduled logical dumps stored in S3/GCS.
* Regular restoration tests (DR drills).

### **Database Security**

* Encryption at rest (AWS KMS / Google KMS).
* Enforced TLS connections.
* Private network connectivity only.
* Separate DB users for each service component.

---

## **5. Logging, Monitoring & Alerting**

* **Prometheus + Grafana** (self-hosted or managed).
* **CloudWatch / Cloud Logging** as centralized log store.
* **FluentBit / Fluentd** as log forwarder.
* **Alertmanager / Cloud Alerts** integrated with Slack/PagerDuty.
* Distributed tracing with **OpenTelemetry + Jaeger / Cloud Trace**.

---

## **6. Security & Compliance**

* Centralized IAM with MFA enforced.
* KMS-encrypted secrets.
* Secrets management: AWS Secrets Manager / GCP Secret Manager.
* Least privilege for all IAM roles.
* WAF, Shield / Cloud Armor for L7 protection.
* CloudTrail / Cloud Audit Logging enabled everywhere.

---

## **7. Cost Optimization**

* Use **spot instances** for dev and non-critical workloads.
* Autoscaling for nodes and pods.
* Lifecycle policies for container images and logs.
* Right-size RDS/GKE/EKS instances based on monitoring.

---

## **8. Disaster Recovery Strategy**

* Define RPO/RTO targets (suggested: RPO < 1 hour, RTO < 30 minutes).
* Multi‑AZ deployments for all stateful services.
* Cross-region backups.
* Documented runbooks for:

  * Cluster recreation
  * Database restoration
  * Load balancer or node group failure

## **High-Level Architecture Diagram (Mermaid)**
```
graph TB
    subgraph Internet
        User[Users]
    end
    
    subgraph "AWS/GCP Production Account"
        subgraph "VPC - Multi-AZ"
            subgraph "Public Subnets"
                CDN[CloudFront/Cloud CDN]
                WAF[WAF]
                ALB[Application Load Balancer]
                NAT[NAT Gateway]
            end
            
            subgraph "Private Subnets"
                subgraph "EKS/GKE Cluster"
                    Frontend[Frontend Pods<br/>React]
                    Backend[Backend Pods<br/>Flask]
                end
                RDS[(RDS PostgreSQL<br/>Multi-AZ)]
            end
        end
        
        ECR[Container Registry<br/>ECR/Artifact Registry]
        Monitoring[Prometheus + Grafana]
    end
    
    subgraph "Shared Services Account"
        CI[CI/CD<br/>GitHub Actions/GitLab CI]
        ArgoCD[Argo CD<br/>GitOps]
    end
    
    User --> CDN
    CDN --> WAF
    WAF --> ALB
    ALB --> Frontend
    Frontend --> Backend
    Backend --> RDS
    
    CI --> ECR
    ArgoCD --> Frontend
    ArgoCD --> Backend
    ECR -.pull images.-> Frontend
    ECR -.pull images.-> Backend
    
    Frontend -.metrics.-> Monitoring
    Backend -.metrics.-> Monitoring
```