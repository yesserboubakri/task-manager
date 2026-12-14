
# ==========================================
# 1. TERRAFORM CONFIGURATION
# ==========================================

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# ==========================================
# 2. AWS PROVIDER
# ==========================================

provider "aws" {
  region = "eu-north-1"
}

# ==========================================
# 3. UBUNTU 24.04 AMI
# ==========================================

data "aws_ssm_parameter" "ubuntu_ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# ==========================================
# 4. SSH KEY PAIR
# ==========================================

resource "aws_key_pair" "taskmanager_key" {
  key_name   = "taskmanager-key-terraform"
  public_key = file("/home/yesser/.ssh/taskmanager-key.pem.pub")
}

# ==========================================
# 5. SECURITY GROUP
# ==========================================

resource "aws_security_group" "taskmanager_sg" {
  name        = "taskmanager-sg-terraform"
  description = "Security group for Task Manager (Terraform)"

  # SSH access
  ingress {
    description = "SSH access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  # Task Manager application
  ingress {
    description = "Application access"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outgoing traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "taskmanager-sg-terraform"
  }
}

# ==========================================
# 6. EC2 INSTANCE
# ==========================================

resource "aws_instance" "taskmanager_ec2" {
  ami           = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type = "t3.micro"

  key_name = aws_key_pair.taskmanager_key.key_name

  vpc_security_group_ids = [
    aws_security_group.taskmanager_sg.id
  ]

  associate_public_ip_address = true

  tags = {
    Name = "task-manager-terraform"
  }
  lifecycle {
    ignore_changes = [ami]
  }

}

# ==========================================
# 7. OUTPUTS
# ==========================================

output "public_ip" {
  description = "Public IP address of EC2"
  value       = aws_instance.taskmanager_ec2.public_ip
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.taskmanager_ec2.id
}

output "security_group_id" {
  description = "Security Group ID"
  value       = aws_security_group.taskmanager_sg.id
}
