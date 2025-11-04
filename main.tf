# Provider Configuration

provider "aws" {
  region = "ap-south-1"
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
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "OLake UI Access"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "olake-sg"
    Project = "OLake"
    Env     = "Dev"
  }
}


# Data Source - Default VPC

data "aws_vpc" "default" {
  default = true
}

# EC2 Instance (Ubuntu 22.04)

resource "aws_instance" "olake_vm" {
  ami           = "ami-0522ab6e1ddcc7055" # Ubuntu 22.04 LTS (ap-south-1)
  instance_type = "t3.xlarge"             # 4 vCPU, 16GB RAM
  key_name      = "DevOps"                # Your existing key pair

  vpc_security_group_ids = [aws_security_group.olake_sg.id]

  root_block_device {
    volume_size = 50 # 50GB Storage
    volume_type = "gp3"
  }

  tags = {
    Name    = "olake-vm"
    Project = "OLake"
    Env     = "Dev"
    Owner   = "DevOpsTeam"
  }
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
