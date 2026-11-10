variable "region" {
  description = "AWS región. Na tomto účte SCP povoľuje vytváranie EC2/VPC len v eu-north-1 (Štokholm), eu-central-1 aj us-east-1 sú zakázané."
  type        = string
  default     = "eu-north-1"
}

variable "my_ip" {
  description = "Moja verejná IP adresa (bez /32). SSH aj aplikácia sa povolia len z nej."
  type        = string
}

variable "instance_type" {
  description = "Typ EC2 inštancie. minikube potrebuje aspoň 2 vCPU a 4 GB RAM. Free plan povoľuje len free-tier typy, t3.medium nie je medzi nimi."
  type        = string
  default     = "c7i-flex.large"
}

variable "public_key_path" {
  description = "Cesta k verejnému SSH kľúču, ktorý sa nahrá do inštancie"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "node_port" {
  description = "NodePort frontendu (30000-32767). Rovnaký port je v Security Group aj v Helm chartu."
  type        = number
  default     = 30080
}

variable "ami_id" {
  description = "ID AMI. Prázdne = automaticky najnovší Ubuntu 24.04 LTS amd64 od Canonicalu v danom regióne."
  type        = string
  default     = ""
}
