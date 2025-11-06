# Provider Configuration for Helm (if needed)
# Note: We'll use remote-exec instead since kubeconfig is on the remote instance

# Null resource to install OLake using Helm
resource "null_resource" "install_olake" {
  depends_on = [
    aws_instance.olake_vm,
    # Wait a bit more for Minikube to be fully ready
    null_resource.wait_for_minikube
  ]

  # Trigger re-creation if instance changes
  triggers = {
    instance_id = aws_instance.olake_vm.id
  }

  connection {
    type        = "ssh"
    user        = var.ssh_user
    host        = aws_instance.olake_vm.public_ip
    private_key = file(var.private_key_path)
    timeout     = var.ssh_timeout
  }

  provisioner "remote-exec" {
    inline = [
      "#!/bin/bash",
      "set -e",
      "echo '=== Installing OLake with Helm ==='",
      "# Source environment variables for kubectl and helm",
      "export MINIKUBE_HOME=/home/ubuntu/.minikube",
      "export KUBECONFIG=/home/ubuntu/.kube/config",
      "# Wait for Minikube to be fully ready (additional check)",
      "echo 'Waiting for Minikube to be fully ready...'",
      "max_attempts=${var.minikube_ready_max_attempts}",
      "attempt=0",
      "while [ $attempt -lt $max_attempts ]; do",
      "  if kubectl get nodes >/dev/null 2>&1; then",
      "    echo 'Minikube cluster is ready!'",
      "    sleep 100",
      "    break",
      "  fi",
      "  attempt=$((attempt + 1))",
      "  echo \"Waiting for cluster... (attempt $attempt/$max_attempts)\"",
      "  sleep ${var.minikube_ready_retry_interval}",
      "done",
      "if [ $attempt -eq $max_attempts ]; then",
      "  echo 'Error: Minikube cluster did not become ready in time'",
      "  exit 1",
      "fi",
      "# Add the OLake helm repository",
      "echo 'Adding OLake helm repository...'",
      "helm repo add ${var.helm_release_name} ${var.helm_repo_url}",
      "helm repo update",
      "# Check if OLake is already installed",
      "if helm list -n default | grep -q ${var.helm_release_name} || helm list -A | grep -q ${var.helm_release_name}; then",
      "  echo 'OLake is already installed. Upgrading...'",
      "  helm upgrade ${var.helm_release_name} ${var.helm_release_name}/${var.helm_chart_name} --wait --timeout ${var.helm_timeout}",
      "else",
      "  echo 'Installing OLake...'",
      "  helm install ${var.helm_release_name} ${var.helm_release_name}/${var.helm_chart_name} --wait --timeout ${var.helm_timeout}",
      "fi",
      "# Verify installation",
      "echo 'Verifying OLake installation...'",
      "sleep 10",
      "helm list | grep ${var.helm_release_name}",
      "kubectl get pods -l app=${var.helm_release_name} || kubectl get pods | grep ${var.helm_release_name}",
      "kubectl get svc -l app=${var.helm_release_name} || kubectl get svc | grep ${var.helm_release_name}",
      "echo '=== OLake installed successfully! ==='",
      "echo 'To check OLake status, run on the instance:'",
      "echo '  helm list | grep ${var.helm_release_name}'",
      "echo '  kubectl get pods | grep ${var.helm_release_name}'",
      "echo '  kubectl get svc | grep ${var.helm_release_name}'",
    ]
  }
}

# Null resource to wait for Minikube to be ready
# This ensures Minikube is fully initialized before trying to install OLake
resource "null_resource" "wait_for_minikube" {
  depends_on = [aws_instance.olake_vm]

  triggers = {
    instance_id = aws_instance.olake_vm.id
  }

  connection {
    type        = "ssh"
    user        = var.ssh_user
    host        = aws_instance.olake_vm.public_ip
    private_key = file(var.private_key_path)
    timeout     = var.ssh_timeout
  }

  provisioner "remote-exec" {
    inline = [
      "#!/bin/bash",
      "set -e",
      "echo 'Waiting for Minikube to be fully ready...'",
      "export MINIKUBE_HOME=/home/ubuntu/.minikube",
      "export KUBECONFIG=/home/ubuntu/.kube/config",
      "# Wait for kubectl to work (cluster ready)",
      "max_attempts=${var.minikube_ready_max_attempts}",
      "attempt=0",
      "while [ $attempt -lt $max_attempts ]; do",
      "  if kubectl get nodes >/dev/null 2>&1 && kubectl get nodes | grep -q Ready; then",
      "    echo '✓ Minikube cluster is ready!'",
      "    kubectl get nodes",
      "    break",
      "  fi",
      "  attempt=$((attempt + 1))",
      "  if [ $((attempt % 5)) -eq 0 ]; then",
      "    echo \"Waiting for cluster... (attempt $attempt/$max_attempts)\"",
      "  fi",
      "  sleep ${var.minikube_ready_retry_interval}",
      "done",
      "if [ $attempt -eq $max_attempts ]; then",
      "  echo 'Error: Minikube cluster did not become ready in time'",
      "  exit 1",
      "fi",
      "# Additional wait for all system pods to be ready",
      "echo 'Waiting for system pods to be ready...'",
      "sleep 30",
      "kubectl get pods --all-namespaces",
      "echo 'Minikube is ready for OLake installation!'",
    ]
  }
}

# Output for OLake
output "olake_status" {
  description = "Status of OLake installation"
  value       = "OLake installation initiated. Check installation status on the instance."
}

output "olake_access_info" {
  description = "How to access OLake"
  value       = <<-EOT
    OLake is installed via Helm on the Minikube cluster.
    
    To check status on the instance:
      ssh -i ${var.private_key_path} ${var.ssh_user}@${aws_instance.olake_vm.public_ip}
      helm list | grep ${var.helm_release_name}
      kubectl get pods | grep ${var.helm_release_name}
      kubectl get svc | grep ${var.helm_release_name}
      
    To get the service details:
      kubectl get svc -A | grep ${var.helm_release_name}
      kubectl get pods -A | grep ${var.helm_release_name}
  EOT
}

