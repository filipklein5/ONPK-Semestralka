output "public_ip" {
  description = "Verejná IP inštancie"
  value       = aws_instance.minikube.public_ip
}

output "ssh" {
  description = "Príkaz na pripojenie"
  value       = "ssh ubuntu@${aws_instance.minikube.public_ip}"
}

output "app_url" {
  description = "Adresa aplikácie"
  value       = "http://${aws_instance.minikube.public_ip}:${var.node_port}"
}

output "ingress_node_port" {
  description = "NodePort pre príkaz scripts/install.sh aws"
  value       = var.node_port
}

output "instance_id" {
  value = aws_instance.minikube.id
}

output "git_revision" {
  value = var.git_revision
}
