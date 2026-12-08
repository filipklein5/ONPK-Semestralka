variable "region" {
  description = "AWS región. Na tomto účte SCP povoľuje vytváranie EC2/VPC len v eu-north-1 (Štokholm), eu-central-1 aj us-east-1 sú zakázané."
  type        = string
  default     = "eu-north-1"
}

variable "my_ip" {
  description = "Moja verejná IP adresa (bez /32). SSH aj aplikácia sa povolia len z nej."
  type        = string

  validation {
    condition     = can(cidrnetmask("${var.my_ip}/32"))
    error_message = "my_ip musí byť verejná IPv4 adresa bez masky."
  }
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
  description = "Traefik NodePort (30000-32767). Používa ho aj Security Group a Minikube."
  type        = number
  default     = 30080

  validation {
    condition     = var.node_port >= 30000 && var.node_port <= 32767 && floor(var.node_port) == var.node_port
    error_message = "node_port musí byť celé číslo v rozsahu 30000–32767."
  }
}

variable "ami_id" {
  description = "ID AMI. Prázdne = automaticky najnovší Ubuntu 24.04 LTS amd64 od Canonicalu v danom regióne."
  type        = string
  default     = ""
}

variable "name_prefix" {
  description = "Prefix názvov AWS zdrojov. Pre samostatné nasadenie v tom istom účte použite jedinečný prefix a state."
  type        = string
  default     = "onpk"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}[a-z0-9]$", var.name_prefix))
    error_message = "name_prefix musí mať 3–32 malých písmen, číslic alebo pomlčiek, začínať písmenom a končiť písmenom alebo číslicou."
  }
}
