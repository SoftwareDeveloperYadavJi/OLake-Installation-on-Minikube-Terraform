# AWS Configuration Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "ap-south-1"
}

# EC2 Instance Variables
variable "instance_ami" {
  description = "AMI ID for the EC2 instance (Ubuntu 22.04 LTS)"
  type        = string
  default     = "ami-0522ab6e1ddcc7055"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.xlarge"
}

variable "key_name" {
  description = "Name of the AWS key pair for SSH access"
  type        = string
  default     = "DevOps"
}

variable "root_volume_size" {
  description = "Size of the root volume in GB"
  type        = number
  default     = 50
}

variable "root_volume_type" {
  description = "Type of the root volume (gp2, gp3, io1, etc.)"
  type        = string
  default     = "gp3"
}

# Security Group Variables
variable "ssh_port" {
  description = "SSH port for access"
  type        = number
  default     = 22
}

variable "olake_ui_port" {
  description = "OLake UI port"
  type        = number
  default     = 8000
}

variable "nginx_http_port" {
  description = "Nginx Ingress HTTP NodePort"
  type        = number
  default     = 30080
}

variable "nginx_https_port" {
  description = "Nginx Ingress HTTPS NodePort"
  type        = number
  default     = 30443
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed for ingress rules"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# Minikube Configuration Variables
variable "minikube_cpus" {
  description = "Number of CPUs allocated to Minikube"
  type        = number
  default     = 3
}

variable "minikube_memory" {
  description = "Memory allocated to Minikube in MB"
  type        = number
  default     = 6144
}

# SSH Connection Variables
variable "private_key_path" {
  description = "Path to the private key file for SSH connection"
  type        = string
  default     = "C:/Users/nitin/OneDrive/Desktop/DevOps.pem"
}

variable "ssh_user" {
  description = "SSH user for remote connections"
  type        = string
  default     = "ubuntu"
}

variable "ssh_timeout" {
  description = "SSH connection timeout"
  type        = string
  default     = "15m"
}

# Helm/OLake Configuration Variables
variable "helm_repo_url" {
  description = "OLake Helm repository URL"
  type        = string
  default     = "https://datazip-inc.github.io/olake-helm"
}

variable "helm_release_name" {
  description = "Name of the Helm release for OLake"
  type        = string
  default     = "olake"
}

variable "helm_chart_name" {
  description = "Name of the Helm chart (usually same as release name)"
  type        = string
  default     = "olake"
}

variable "helm_timeout" {
  description = "Timeout for Helm operations"
  type        = string
  default     = "10m"
}

variable "minikube_ready_max_attempts" {
  description = "Maximum number of attempts to wait for Minikube to be ready"
  type        = number
  default     = 100
}

variable "minikube_ready_retry_interval" {
  description = "Interval in seconds between retries for Minikube readiness check"
  type        = number
  default     = 5
}

# Tag Variables
variable "project_name" {
  description = "Project name for resource tagging"
  type        = string
  default     = "OLake"
}

variable "environment" {
  description = "Environment name (Dev, Staging, Prod)"
  type        = string
  default     = "Dev"
}

variable "owner" {
  description = "Owner/Team name for resource tagging"
  type        = string
  default     = "DevOpsTeam"
}

variable "additional_tags" {
  description = "Additional tags to apply to resources"
  type        = map(string)
  default     = {}
}

