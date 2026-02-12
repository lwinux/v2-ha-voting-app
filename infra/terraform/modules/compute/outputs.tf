output instance_names {
  description = "instance names"
  value       = [for name, m in module.ec2_instance : name]
}

output "instance_ids" {
  description = "instance id's by instance name"
  value       = { for name, m in module.ec2_instance : name => m.id }
}

output "private_ips" {
  description = "private ip's by instance name"
  value       = { for name, m in module.ec2_instance : name => m.private_ip }
}

output "public_ips" {
  description = "public ip's by instance name (null/empty for private instances)"
  value       = { for name, m in module.ec2_instance : name => m.public_ip }
}

output "public_dns" {
  description = "dns by instance name (null/empty for private instances)"
  value       = { for name, m in module.ec2_instance : name => m.public_dns }
}

output "security_group_ids" {
  description = "sg id's by instance name"
  value       = { for name, m in module.ec2_instance : name => m.security_group_id }
}