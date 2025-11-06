# OLake Installation on Minikube

Automated Terraform infrastructure to deploy OLake on a Minikube cluster running on AWS EC2.

## Cloud Provider

This project uses **Amazon Web Services (AWS)** as the cloud provider. The infrastructure is deployed in the AWS cloud with the following AWS services:

- **Amazon EC2**: Virtual compute instance (Ubuntu 22.04 LTS) hosting the Minikube cluster
- **AWS Security Groups**: Network security rules controlling inbound/outbound traffic
- **AWS VPC**: Virtual Private Cloud (using default VPC) for network isolation
- **Amazon EBS**: Elastic Block Store volumes for EC2 instance storage (GP3 volumes)

The deployment is region-agnostic and can be configured for any AWS region (default: `ap-south-1`). All AWS resources are tagged for better resource management and cost tracking.

## Approach

This project follows a **three-tier automation approach** to deploy OLake on a Kubernetes cluster:

### 1. Infrastructure as Code (IaC) with Terraform
- **Cloud Provisioning**: Uses Terraform to provision AWS EC2 instances with appropriate instance types (default: t3.xlarge - 4 vCPU, 16GB RAM)
- **Network Security**: Automatically configures AWS Security Groups with rules for SSH (port 22), OLake UI (port 8000), and Nginx Ingress (ports 30080, 30443)
- **Resource Tagging**: Implements consistent tagging strategy for all AWS resources (Project, Environment, Owner) for better resource management
- **State Management**: Uses local Terraform state (configurable to S3 backend for production)

### 2. Container Orchestration Setup
- **Bootstrap Automation**: Leverages EC2 `user_data` scripts to automatically install and configure all required tools during instance launch
- **Docker Installation**: Installs Docker Engine as the container runtime for Minikube
- **Kubernetes Tools**: Installs kubectl (Kubernetes CLI) and Minikube (local Kubernetes cluster)
- **Helm Package Manager**: Installs Helm for managing Kubernetes applications
- **Cluster Configuration**: Automatically starts Minikube cluster with specified CPU and memory allocation (default: 3 CPUs, 6GB RAM)
- **Addon Management**: Enables essential Minikube addons (Ingress controller, Storage provisioner) for production-like functionality
- **Kubeconfig Setup**: Properly configures kubeconfig for both root and ubuntu users with correct permissions

### 3. Application Deployment
- **Helm-based Deployment**: Uses Helm charts from the official OLake Helm repository for standardized deployment
- **Readiness Checks**: Implements automated readiness checks to ensure Minikube cluster is fully operational before OLake installation
- **Health Verification**: Verifies OLake installation by checking Helm releases, Kubernetes pods, and services
- **Retry Logic**: Includes retry mechanisms with configurable timeouts to handle transient failures during cluster initialization
- **Remote Execution**: Uses Terraform's remote-exec provisioner to execute Helm commands on the EC2 instance after cluster is ready

### Key Design Decisions
- **Minikube over EKS**: Chose Minikube for cost-effectiveness and simplicity, suitable for development and testing environments
- **User Data Scripts**: Used EC2 user_data for initial setup to minimize manual intervention and ensure idempotent installations
- **Null Resources**: Leveraged Terraform null resources with remote-exec for post-provisioning configuration and application deployment
- **Security Best Practices**: Implemented least-privilege security groups with configurable CIDR blocks (default: 0.0.0.0/0 for development)

## Overview

This Terraform project automates the complete setup of:
- **AWS EC2 instance** (Ubuntu 22.04 LTS) with required security groups in AWS VPC
- **Minikube Kubernetes cluster** with Docker runtime running on the EC2 instance
- **OLake application deployment** via Helm charts with automated health checks
- **Network configuration** with proper security group rules for secure access

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0 installed
- AWS Key Pair created and accessible
- SSH private key file path configured

## Quick Start

1. **Configure Variables**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values (especially private_key_path and key_name)
   ```

2. **Initialize Terraform**
   ```bash
   terraform init
   ```

3. **Plan and Apply**
   ```bash
   terraform plan
   terraform apply
   ```

4. **Access the Instance**
   ```bash
   ssh -i <your-key.pem> ubuntu@<instance-public-ip>
   ```

5. **Verify OLake Installation**
   ```bash
   kubectl get pods | grep olake
   kubectl get svc | grep olake
   helm list | grep olake
   ```

6. **Access OLake UI**
   ```bash
   kubectl port-forward -n default svc/olake-ui 8000:8000 --address 0.0.0.0
   ```
   Then access the UI at `http://<instance-public-ip>:8000`

## Project Structure

- **`main.tf`** - Core infrastructure: EC2 instance, security groups, Minikube installation via user_data
- **`variables.tf`** - All configurable variables with defaults
- **`olake-installation.tf`** - Helm-based OLake deployment with readiness checks
- **`terraform.tfvars.example`** - Example configuration file

## Key Features

- ✅ Automated Docker, kubectl, Minikube, and Helm installation
- ✅ Minikube cluster auto-configuration with ingress and storage provisioner
- ✅ Automated OLake deployment via Helm with health checks
- ✅ Proper kubeconfig setup for ubuntu user
- ✅ Security groups configured for SSH, OLake UI, and Nginx Ingress ports

## Accessing OLake UI

To access the OLake UI on port 8000, run the following command on the EC2 instance:

```bash
kubectl port-forward -n default svc/olake-ui 8000:8000 --address 0.0.0.0
```

Then access the UI in your browser at: `http://<instance-public-ip>:8000`

**Note**: The port-forward command must remain running. To run it in the background, use:
```bash
nohup kubectl port-forward -n default svc/olake-ui 8000:8000 --address 0.0.0.0 > /dev/null 2>&1 &
```

## Outputs

After `terraform apply`, you'll get:
- Instance public/private IP addresses
- Instance ID
- OLake access information

## Configuration

Key variables to customize in `terraform.tfvars`:
- `instance_type` - EC2 instance size (default: t3.xlarge)
- `minikube_cpus` - CPU allocation for Minikube (default: 3)
- `minikube_memory` - Memory for Minikube in MB (default: 6144)
- `private_key_path` - Path to your SSH private key
- `key_name` - AWS Key Pair name

## Troubleshooting

- **Minikube not ready**: Check cloud-init logs: `sudo journalctl -u cloud-final`
- **OLake installation fails**: Verify Helm repo: `helm repo list`
- **kubectl not working**: Ensure environment variables: `export KUBECONFIG=/home/ubuntu/.kube/config`

## Cleanup

```bash
terraform destroy
```

---

**Note**: The infrastructure uses local Terraform state by default. For production, configure S3 backend in `main.tf`.
