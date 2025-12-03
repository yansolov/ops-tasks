# AWS EKS Cluster with Karpenter and Multi-Architecture Support

This Terraform module sets up an Amazon EKS cluster with Karpenter for automatic node provisioning, supporting both x86 and ARM64 (Graviton) instances.

## Features

- **Multi-Architecture Support**: Run workloads on both x86 and ARM64 (Graviton) instances
- **Cost Optimization**: Utilizes Spot Instances by default with fallback to On-Demand
- **Automatic Scaling**: Karpenter automatically provisions nodes based on workload requirements
- **High Availability**: Deployed across multiple availability zones
- **Security**: IAM roles for service accounts, security group rules, and encrypted storage

## Prerequisites

1. [AWS CLI](https://aws.amazon.com/cli/) configured with appropriate credentials
2. [Terraform](https://www.terraform.io/downloads.html) (>= 1.0.0)
3. [kubectl](https://kubernetes.io/docs/tasks/tools/)
4. [aws-iam-authenticator](https://docs.aws.amazon.com/eks/latest/userguide/install-aws-iam-authenticator.html)
5. [Helm](https://helm.sh/docs/intro/install/) (for Karpenter installation)

## Getting Started

### 1. AWS Credentials Setup

1. **Install AWS CLI** if not already installed:  
https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html

2. **Configure AWS credentials**:
   ```bash
   aws configure
   ```
   You'll be prompted to enter:
   - AWS Access Key ID
   - AWS Secret Access Key
   - Default region name (e.g., `us-west-2`)
   - Default output format (press Enter for default)

3. **Verify AWS credentials**:
   ```bash
   aws sts get-caller-identity
   ```

### 2. Required Variables

Create a `terraform.tfvars` file in the project root with the following variables:

```hcl
# AWS Region to deploy the cluster
aws_region = "us-west-2"

# EKS Cluster name
cluster_name = "my-eks-cluster"

# Environment name (used for tagging)
environment = "dev"

# VPC CIDR block
vpc_cidr = "10.0.0.0/16"

# Enable IAM Roles for Service Accounts (IRSA)
enable_irsa = true
```

### 3. Optional Variables (modify if needed)

In `variables.tf`, you can find additional variables that can be customized:

- `eks_version`: EKS cluster version (default: "1.27")
- `instance_types`: List of instance types for the initial node group
- `min_size`, `max_size`, `desired_size`: Auto-scaling group parameters

### 4. Initialize Terraform

```bash
# Initialize Terraform and download providers
terraform init

# Verify the configuration
terraform validate
```

### 5. Plan and Apply

```bash
# Review the execution plan
terraform plan -out=tfplan

# Apply the configuration (will prompt for confirmation)
terraform apply tfplan
```

### 6. Post-Deployment Setup

After the cluster is created, set up kubectl:

```bash
# Update kubeconfig
aws eks --region $(terraform output -raw region) update-kubeconfig --name $(terraform output -raw cluster_name)

# Verify cluster access
kubectl get nodes
```

### 7. Install Karpenter (if not installed automatically)

```bash
# Add Karpenter Helm repository
helm repo add karpenter https://charts.karpenter.sh
helm repo update

# Install Karpenter
helm install karpenter karpenter/karpenter \
  --namespace karpenter \
  --create-namespace \
  --version v0.27.3 \
  --set serviceAccount.create=false \
  --set controller.clusterName=$(terraform output -raw cluster_name) \
  --set controller.clusterEndpoint=$(terraform output -raw cluster_endpoint) \
  --set defaultProvisioner.create=false \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"=$(terraform output -raw karpenter_controller_iam_role_arn)
```

### 8. Verify Installation

```bash
# Check Karpenter pods
kubectl get pods -n karpenter

# Check Karpenter logs
kubectl logs -f -n karpenter -l app.kubernetes.io/name=karpenter -c controller
```

### 9. Deploy Test Workloads

Follow the examples in the "Deploying Workloads" section to deploy applications on both x86 and ARM64 nodes.

### 10. Clean Up (When Done)

```bash
# Delete all resources
terraform destroy

# If any resources fail to delete, clean up manually
aws cloudformation delete-stack --stack-name <stack-name> --region <region>
```

## Directory Structure

```
.
├── main.tf           # Main Terraform configuration
├── variables.tf      # Variable declarations
├── outputs.tf        # Output definitions
├── vpc.tf            # VPC and networking configuration
├── eks.tf            # EKS cluster configuration
├── karpenter.tf      # Karpenter setup
└── node-templates/   # Karpenter node templates
    ├── x86.yaml      # x86 instance template
    └── arm64.yaml    # ARM64 (Graviton) instance template
```

## Usage

1. **Initialize Terraform**:
   ```bash
   terraform init
   ```

2. **Review the execution plan**:
   ```bash
   terraform plan
   ```

3. **Apply the configuration**:
   ```bash
   terraform apply
   ```

4. **Configure kubectl**:
   ```bash
   aws eks --region $(terraform output -raw region) update-kubeconfig --name $(terraform output -raw cluster_name)
   ```

5. **Verify the cluster**:
   ```bash
   kubectl get nodes
   ```

## Deploying Workloads

### Deploy to x86 Nodes

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: x86-app
  namespace: test
spec:
  replicas: 2
  selector:
    matchLabels:
      app: x86-app
  template:
    metadata:
      labels:
        app: x86-app
    spec:
      nodeSelector:
        node.kubernetes.io/instance-type: x86
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: "100m"
            memory: "128Mi"
          limits:
            cpu: "500m"
            memory: "512Mi"
```

### Deploy to ARM64 (Graviton) Nodes

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: arm64-app
  namespace: test
spec:
  replicas: 2
  selector:
    matchLabels:
      app: arm64-app
  template:
    metadata:
      labels:
        app: arm64-app
    spec:
      nodeSelector:
        node.kubernetes.io/instance-type: arm64
      containers:
      - name: nginx
        image: arm64v8/nginx:latest
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: "100m"
            memory: "128Mi"
          limits:
            cpu: "500m"
            memory: "512Mi"
```

## Monitoring Karpenter

Check Karpenter logs:
```bash
kubectl logs -f -n karpenter -l app.kubernetes.io/name=karpenter -c controller
```

View Karpenter metrics:
```bash
kubectl port-forward -n karpenter svc/karpenter-metrics 8080:8080
# Then visit http://localhost:8080/metrics
```

## Clean Up

To destroy all resources:
```bash
terraform destroy
```
