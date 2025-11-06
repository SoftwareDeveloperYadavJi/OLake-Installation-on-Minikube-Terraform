# OLake Installation on Minikube

Automated Terraform infrastructure to deploy OLake on a Minikube cluster running on AWS EC2.

## Approach

**Infrastructure as Code**: Provision AWS EC2 instance with automated Minikube setup using Terraform. **Container Orchestration**: Install and configure Minikube cluster with Docker, kubectl, and Helm via user_data scripts. **Application Deployment**: Deploy OLake using Helm charts with automated readiness checks and health verification.

## Overview

This Terraform project automates the complete setup of:
- AWS EC2 instance (Ubuntu 22.04) with required security groups
- Minikube Kubernetes cluster with Docker runtime
- OLake application deployment via Helm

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
