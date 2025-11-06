# Provider Configuration

provider "aws" {
  region = var.aws_region
}

#############################
# Backend (Remote State in S3)
#############################
terraform {
  # Using local backend temporarily - switch back to S3 after bucket permissions are fixed
  backend "local" {
    path = "terraform.tfstate"
  }

  # Uncomment below and comment out "local" backend once S3 bucket permissions are fixed
  # backend "s3" {
  #   bucket = "my-terraform-state-bucket"
  #   key    = "infrastructure/ec2-instance/terraform.tfstate"
  #   region = "us-west-2"
  #   # encrypt = true  # Uncomment if bucket uses server-side encryption
  #   # dynamodb_table = "terraform-state-lock"  # Uncomment if using DynamoDB for state locking
  # }
}


# Security Group

resource "aws_security_group" "olake_sg" {
  name        = "olake-sg"
  description = "Security group for OLake VM"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH Access"
    from_port   = var.ssh_port
    to_port     = var.ssh_port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  ingress {
    description = "OLake UI Access"
    from_port   = var.olake_ui_port
    to_port     = var.olake_ui_port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  ingress {
    description = "Nginx Ingress HTTP (NodePort)"
    from_port   = var.nginx_http_port
    to_port     = var.nginx_http_port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  ingress {
    description = "Nginx Ingress HTTPS (NodePort)"
    from_port   = var.nginx_https_port
    to_port     = var.nginx_https_port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    {
      Name    = "olake-sg"
      Project = var.project_name
      Env     = var.environment
    },
    var.additional_tags
  )
}


# Data Source - Default VPC

data "aws_vpc" "default" {
  default = true
}

# EC2 Instance (Ubuntu 22.04)

resource "aws_instance" "olake_vm" {
  ami           = var.instance_ami
  instance_type = var.instance_type
  key_name      = var.key_name

  vpc_security_group_ids = [aws_security_group.olake_sg.id]

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = var.root_volume_type
  }

  user_data = <<-EOF
              #!/bin/bash
              set -e

              # Update system
              apt-get update -y
              apt-get upgrade -y

              # Install required packages
              apt-get install -y curl wget apt-transport-https ca-certificates gnupg lsb-release

              # ============================================
              # 1. Install Docker
              # ============================================
              echo "Installing Docker..."
              if ! command -v docker &> /dev/null; then
                # Add Docker's official GPG key
                install -m 0755 -d /etc/apt/keyrings
                curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
                chmod a+r /etc/apt/keyrings/docker.gpg

                # Set up Docker repository
                echo \
                  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
                  $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

                # Install Docker Engine
                apt-get update -y
                apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

                # Start and enable Docker
                systemctl start docker
                systemctl enable docker

                # Add current user to docker group (for non-root access)
                usermod -aG docker ubuntu || true
              else
                echo "Docker is already installed"
              fi

              # ============================================
              # 2. Install kubectl
              # ============================================
              echo "Installing kubectl..."
              if ! command -v kubectl &> /dev/null; then
                # Download kubectl
                curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
                chmod +x kubectl
                mv kubectl /usr/local/bin/
                kubectl version --client
              else
                echo "kubectl is already installed"
              fi

              # ============================================
              # 3. Install Minikube
              # ============================================
              echo "Installing Minikube..."
              if ! command -v minikube &> /dev/null; then
                curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
                install minikube-linux-amd64 /usr/local/bin/minikube
                rm minikube-linux-amd64
                minikube version
              else
                echo "Minikube is already installed"
              fi

              # ============================================
              # 4. Install Helm
              # ============================================
              echo "Installing Helm..."
              if ! command -v helm &> /dev/null; then
                curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
                helm version
              else
                echo "Helm is already installed"
              fi

              # ============================================
              # 5. Start Minikube with configuration
              # ============================================
              echo "Starting Minikube..."
              # Wait for Docker to be fully ready
              sleep 10

              # Start Minikube with specified configuration as root
              # (user_data runs as root, so we use --force to allow docker driver)
              # Minikube normally doesn't allow docker driver as root, but --force overrides this
              export MINIKUBE_HOME=/root
              minikube start --cpus=${var.minikube_cpus} --memory=${var.minikube_memory} --driver=docker --force

              # Wait for Minikube to be ready
              echo "Waiting for Minikube to be ready..."
              sleep 30
              
              # Verify Minikube is running
              minikube status
              
              # Extract kubeconfig from minikube container
              echo "Extracting kubeconfig from minikube container..."
              export MINIKUBE_HOME=/root
              mkdir -p /root/.kube
              
              # Wait for minikube container to be fully ready
              MAX_RETRIES=10
              RETRY_COUNT=0
              while ! docker exec minikube ls /etc/kubernetes/admin.conf >/dev/null 2>&1 && [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
                sleep 3
                RETRY_COUNT=$((RETRY_COUNT + 1))
                echo "Waiting for minikube container to be ready... ($RETRY_COUNT/$MAX_RETRIES)"
              done
              
              # Extract kubeconfig from minikube container
              docker exec minikube cat /etc/kubernetes/admin.conf > /root/.kube/config 2>/dev/null || \
              docker exec minikube cat /var/lib/minikube/certs/admin.conf > /root/.kube/config 2>/dev/null || \
              docker exec minikube cat /root/.kube/config > /root/.kube/config 2>/dev/null || true
              
              # Verify we got a valid config
              if [ -s /root/.kube/config ] && grep -q "certificate-authority-data\|server:" /root/.kube/config; then
                echo "✓ Extracted kubeconfig from container ($(wc -l < /root/.kube/config) lines)"
                
                # Get the forwarded port from docker
                MINIKUBE_PORT=$(docker port minikube 8443/tcp 2>/dev/null | cut -d: -f2 | head -1 || echo "")
                if [ ! -z "$MINIKUBE_PORT" ]; then
                  echo "Updating server URL to use localhost:$MINIKUBE_PORT"
                  sed -i "s|server: https://.*|server: https://127.0.0.1:$MINIKUBE_PORT|g" /root/.kube/config
                fi
              else
                echo "✗ Warning: Could not extract kubeconfig from container, will try alternative methods"
              fi

              # Copy configuration to ubuntu user for non-root access
              echo "Copying Minikube configuration to ubuntu user..."
              
              # Create directories with proper permissions
              mkdir -p /home/ubuntu/.kube /home/ubuntu/.minikube
              
              # Copy kubeconfig to ubuntu user
              if [ -f /root/.kube/config ] && [ -s /root/.kube/config ] && grep -q "certificate-authority-data\|server:" /root/.kube/config; then
                cp /root/.kube/config /home/ubuntu/.kube/config
                chown ubuntu:ubuntu /home/ubuntu/.kube/config
                chmod 600 /home/ubuntu/.kube/config
                echo "✓ Copied kubeconfig to ubuntu user"
              else
                echo "✗ Warning: /root/.kube/config not valid, trying to extract directly for ubuntu user..."
                # Try to extract directly to ubuntu user's location
                mkdir -p /home/ubuntu/.kube
                docker exec minikube cat /etc/kubernetes/admin.conf > /home/ubuntu/.kube/config 2>/dev/null || \
                docker exec minikube cat /var/lib/minikube/certs/admin.conf > /home/ubuntu/.kube/config 2>/dev/null || true
                
                # Update server URL if we got a valid config
                if [ -s /home/ubuntu/.kube/config ] && grep -q "certificate-authority-data\|server:" /home/ubuntu/.kube/config; then
                  MINIKUBE_PORT=$(docker port minikube 8443/tcp 2>/dev/null | cut -d: -f2 | head -1 || echo "")
                  if [ ! -z "$MINIKUBE_PORT" ]; then
                    sed -i "s|server: https://.*|server: https://127.0.0.1:$MINIKUBE_PORT|g" /home/ubuntu/.kube/config
                  fi
                  chown ubuntu:ubuntu /home/ubuntu/.kube/config
                  chmod 600 /home/ubuntu/.kube/config
                  echo "✓ Extracted kubeconfig directly for ubuntu user"
                else
                  echo "✗ Error: Failed to extract kubeconfig for ubuntu user"
                fi
              fi
              
              # Copy entire .minikube directory structure recursively
              if [ -d /root/.minikube ]; then
                cp -r /root/.minikube/* /home/ubuntu/.minikube/ 2>/dev/null || true
                echo "Copied .minikube directory to ubuntu user"
              fi
              
              # Fix ownership recursively
              chown -R ubuntu:ubuntu /home/ubuntu/.kube /home/ubuntu/.minikube 2>/dev/null || true
              
              # Set proper permissions on kubeconfig
              chmod 600 /home/ubuntu/.kube/config 2>/dev/null || true
              chmod 755 /home/ubuntu/.kube 2>/dev/null || true
              
              # Fix permissions on minikube directory
              chmod -R u+rwX /home/ubuntu/.minikube 2>/dev/null || true
              
              # Update minikube profile config to use ubuntu's paths instead of root's
              # This is important so minikube commands work for ubuntu user
              if [ -f /home/ubuntu/.minikube/profiles/minikube/config.json ]; then
                # Update paths in minikube config to point to ubuntu's home
                sed -i 's|/root/.minikube|/home/ubuntu/.minikube|g' /home/ubuntu/.minikube/profiles/minikube/config.json 2>/dev/null || true
                chown ubuntu:ubuntu /home/ubuntu/.minikube/profiles/minikube/config.json 2>/dev/null || true
                echo "Updated minikube profile configuration for ubuntu user"
              fi
              
              # Fix SSH keys and machine directories permissions
              if [ -d /home/ubuntu/.minikube/machines ]; then
                chmod -R u+rwX /home/ubuntu/.minikube/machines 2>/dev/null || true
                # Fix SSH key permissions (must be 600)
                find /home/ubuntu/.minikube/machines -name "id_rsa" -type f -exec chmod 600 {} \; 2>/dev/null || true
                find /home/ubuntu/.minikube/machines -name "id_rsa.pub" -type f -exec chmod 644 {} \; 2>/dev/null || true
                echo "Fixed permissions on minikube machines directory and SSH keys"
              fi
              
              # Verify kubeconfig exists and is valid
              if [ -f /home/ubuntu/.kube/config ] && [ -s /home/ubuntu/.kube/config ] && grep -q "certificate-authority-data\|server:" /home/ubuntu/.kube/config; then
                echo "✓ Kubeconfig successfully copied to /home/ubuntu/.kube/config ($(wc -l < /home/ubuntu/.kube/config) lines)"
              else
                echo "✗ Error: Kubeconfig not found or invalid after copy operation"
              fi

              # Configure environment for ubuntu user
              # Add kubectl and minikube environment setup to ubuntu's bashrc
              cat >> /home/ubuntu/.bashrc << 'ENVEOF'
              
              # Minikube and Kubernetes environment
              export MINIKUBE_HOME=/home/ubuntu/.minikube
              export KUBECONFIG=/home/ubuntu/.kube/config
              ENVEOF
              
              # Also create a profile script for environment variables
              cat > /home/ubuntu/.kube/env.sh << 'ENVEOF'
              export MINIKUBE_HOME=/home/ubuntu/.minikube
              export KUBECONFIG=/home/ubuntu/.kube/config
              ENVEOF
              chown ubuntu:ubuntu /home/ubuntu/.kube/env.sh
              chmod 644 /home/ubuntu/.kube/env.sh
              
              # Ensure ubuntu user can use docker
              # Add ubuntu to docker group (requires re-login to take effect, but we'll also fix permissions)
              usermod -aG docker ubuntu || true
              
              # As a workaround for current session, adjust docker socket permissions
              # (This is safe since we're in a VM and ubuntu is the only non-root user)
              chmod 666 /var/run/docker.sock 2>/dev/null || true

              # ============================================
              # 6. Enable Required Addons
              # ============================================
              echo "Enabling Minikube addons..."

              # Enable Ingress controller
              minikube addons enable ingress

              # Enable Storage provisioner (for NFS persistent volumes)
              minikube addons enable storage-provisioner

              # Verify storage class exists
              echo "Verifying storage class..."
              sleep 15
              kubectl get storageclass || true

              # Make default storage class if not already set
              kubectl patch storageclass standard -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' || \
              kubectl patch storageclass standard -p '{"metadata": {"annotations":{"storageclass.beta.kubernetes.io/is-default-class":"true"}}}' || true

              # Display Minikube status
              echo "Minikube status:"
              minikube status

              # Display addons status
              echo "Enabled addons:"
              minikube addons list | grep "enabled" || true

              # Display storage classes
              echo "Available storage classes:"
              kubectl get storageclass

              echo "Minikube installation and configuration completed successfully!"
              echo ""
              echo "=== Setup Summary ==="
              echo "✓ Docker installed and running"
              echo "✓ kubectl installed"
              echo "✓ Minikube installed and cluster started"
              echo "✓ Helm installed"
              echo "✓ Ingress addon enabled"
              echo "✓ Storage provisioner addon enabled"
              echo "✓ Default storage class configured"
              echo ""
              echo "=== For Ubuntu User ==="
              if [ -f /home/ubuntu/.kube/config ]; then
                echo "✓ Kubeconfig copied to /home/ubuntu/.kube/config"
              else
                echo "✗ Warning: Kubeconfig not found - please copy manually from /root/.kube/config"
              fi
              echo "✓ Environment variables configured in ~/.bashrc"
              echo ""
              echo "To use kubectl and minikube as ubuntu user:"
              echo "  1. Log out and log back in, OR"
              echo "  2. Run: source /home/ubuntu/.kube/env.sh"
              echo "  3. Then run: kubectl get nodes && minikube status"
              EOF

  tags = merge(
    {
      Name    = "olake-vm"
      Project = var.project_name
      Env     = var.environment
      Owner   = var.owner
    },
    var.additional_tags
  )
}


# Output Variables

output "instance_public_ip" {
  description = "Public IP of the OLake VM"
  value       = aws_instance.olake_vm.public_ip
}

output "instance_id" {
  description = "Instance ID of the OLake VM"
  value       = aws_instance.olake_vm.id
}

output "instance_private_ip" {
  description = "Private IP of the OLake VM"
  value       = aws_instance.olake_vm.private_ip
}

output "minikube_installation_status" {
  description = "Minikube installation and configuration status"
  value       = "Minikube installation script has been configured in user_data. Check cloud-init logs on the instance to verify completion."
}
