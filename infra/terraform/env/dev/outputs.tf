################################################################################
# EC2 Instance Outputs
################################################################################

output "instance_ids" {
  description = "Instance IDs by name"
  value       = module.compute.instance_ids
}

output "instance_private_ips" {
  description = "Private IPs by name"
  value       = module.compute.private_ips
}

output "instance_public_ips" {
  description = "Public IPs by name"
  value       = module.compute.public_ips
}

output "instance_public_dns" {
  description = "Public DNS by name"
  value       = module.compute.public_dns
}

output "instance_security_group_ids" {
  description = "Security group IDs by name"
  value       = module.compute.security_group_ids
}


# output "public_a_public_ip" {
#   description = "Public A public IP"
#   value       = module.compute.public_ips["public_a"]
# }

# output "public_b_public_ip" {
#   description = "Public B public IP"
#   value       = module.compute.public_ips["public_b"]
# }

# output "public_a_public_dns" {
#   description = "Public A public DNS"
#   value       = module.compute.public_dns["public_a"]
# }

# output "public_b_public_dns" {
#   description = "Public B public DNS"
#   value       = module.compute.public_dns["public_b"]
# }

################################################################################
# Network Outputs
################################################################################

output "vpc_id" {
  description = "VPC ID"
  value       = module.aws_vpc.vpc_id
}

output "aws_subnet" {
  description = "Subnet IDs"
  value       = [for i, subnet in module.aws_subnet : subnet.subnet_id]
}

output "aws_subnet_name" {
  description = "Subnet names"
  value       = [for i, subnet_name in module.aws_subnet : module.aws_subnet[i].subnet_name]
}

################################################################################
# Load Balancer Outputs
################################################################################

output "alb_dns_name" {
  description = "Public ALB DNS name (Frontend)"
  value       = aws_lb.alb.dns_name
}

output "alb_zone_id" {
  description = "ALB zone ID"
  value       = aws_lb.alb.zone_id
}

output "alb_arn" {
  description = "ALB ARN"
  value       = aws_lb.alb.arn
}

# Outputs - Network Load Balancers
output "nlb_dns_name" {
  description = "Internal NLB DNS name (Backend)"
  value       = aws_lb.nlb.dns_name
}

output "nlb_arn" {
  description = "NLB ARN"
  value       = aws_lb.nlb.arn
}

################################################################################
# DNS and SSL Certificate Outputs
################################################################################

output "app_domain" {
  description = "Application domain from DNS module"
  value       = module.dns.app_domain
}

output "certificate_arn" {
  description = "ACM certificate ARN"
  value       = module.dns.certificate_arn
}

output "dns_zone_id" {
  description = "Route53 zone ID from DNS module"
  value       = module.dns.zone_id
}

################################################################################
# Target Group Outputs
################################################################################

output "vote_target_group_arn" {
  description = "Vote Target Group ARN"
  value       = aws_lb_target_group.vote_tg.arn
}

output "result_target_group_arn" {
  description = "Result Target Group ARN"
  value       = aws_lb_target_group.result_tg.arn
}

output "backend_target_group_arn" {
  description = "Backend Target Group ARN"
  value       = aws_lb_target_group.backend_tg.arn
}

################################################################################
# Data Layer Outputs - Redis
################################################################################

output "redis_endpoint" {
  description = "Redis cluster endpoint"
  value       = module.redis.redis_endpoint
}

output "redis_connection_string" {
  description = "Redis connection string"
  value       = module.redis.redis_connection_string
}

################################################################################
# Data Layer Outputs - PostgreSQL
################################################################################

output "postgres_endpoint" {
  description = "PostgreSQL RDS endpoint"
  value       = module.rds.db_instance_endpoint
}

output "postgres_address" {
  description = "PostgreSQL RDS address"
  value       = module.rds.db_instance_address
}

output "postgres_port" {
  description = "PostgreSQL RDS port"
  value       = module.rds.db_instance_port
}

output "postgres_database_name" {
  description = "PostgreSQL database name"
  value       = module.rds.db_instance_name
}

output "postgres_connection_string" {
  description = "PostgreSQL connection string"
  value       = module.rds.db_connection_string
  sensitive   = true
}

output "postgres_instance_id" {
  description = "PostgreSQL RDS instance ID"
  value       = module.rds.db_instance_id
}

output "postgres_instance_arn" {
  description = "PostgreSQL RDS instance ARN"
  value       = module.rds.db_instance_arn
}