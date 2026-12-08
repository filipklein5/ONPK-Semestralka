# 1. a 2. VPC s vlastným rozsahom a jeden verejný subnet s Internet Gateway.
# Oficiálny komunitný modul vytvorí VPC, subnet, IGW aj route table.
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.21.0"

  name = "${var.name_prefix}-vpc"
  cidr = "10.0.0.0/16"

  azs                = ["${var.region}a"]
  public_subnets     = ["10.0.1.0/24"]
  enable_nat_gateway = false # netreba, inštancia je vo verejnom subnete
}

# 4. Security Group: iba SSH a port aplikácie, oboje len z mojej IP (nie 0.0.0.0/0).
resource "aws_security_group" "app" {
  name        = "${var.name_prefix}-app"
  description = "SSH a Ingress NodePort z povolenej IP"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${var.my_ip}/32"]
  }

  ingress {
    description = "Ingress NodePort"
    from_port   = var.node_port
    to_port     = var.node_port
    protocol    = "tcp"
    cidr_blocks = ["${var.my_ip}/32"]
  }

  # Inštancia musí ísť von (apt, Docker Hub, stiahnutie minikube).
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_key_pair" "admin" {
  key_name   = "${var.name_prefix}-admin"
  public_key = file(pathexpand(var.public_key_path))
}

# Ubuntu 24.04 LTS (amd64) od Canonicalu, ak nie je zadané ami_id
data "aws_ami" "ubuntu" {
  count       = var.ami_id == "" ? 1 : 0
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# 3. Jedna EC2 inštancia s verejnou IP vo verejnom subnete.
# 5. user_data pri prvom štarte nainštaluje Docker, kubectl, minikube, Helm
#    a spustí minikube.
resource "aws_instance" "minikube" {
  ami                         = var.ami_id != "" ? var.ami_id : data.aws_ami.ubuntu[0].id
  instance_type               = var.instance_type
  subnet_id                   = module.vpc.public_subnets[0]
  vpc_security_group_ids      = [aws_security_group.app.id]
  key_name                    = aws_key_pair.admin.key_name
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/user_data.sh", {
    node_port = var.node_port
  })
  user_data_replace_on_change = true

  volume_tags = local.common_tags

  # Docker obrazy a minikube zaberú viac ako predvolených 8 GB.
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = {
    Name = "${var.name_prefix}-minikube"
  }
}
