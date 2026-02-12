# =============================================================================
# OUTPUTS - Redis Module
# =============================================================================

output "redis_endpoint" {
  description = "Redis cluster endpoint address"
  value       = aws_elasticache_cluster.redis_cluster.cache_nodes[0].address
}

output "redis_port" {
  description = "Redis cluster port"
  value       = aws_elasticache_cluster.redis_cluster.cache_nodes[0].port
}

output "redis_connection_string" {
  description = "Full Redis connection string"
  value       = "${aws_elasticache_cluster.redis_cluster.cache_nodes[0].address}:${aws_elasticache_cluster.redis_cluster.cache_nodes[0].port}"
}


output "redis_security_group_id" {
  description = "Security group ID attached to Redis cluster"
  value       = aws_security_group.redis_sg.id
}

output "redis_arn" {
  description = "Redis cluster ARN"
  value       = aws_elasticache_cluster.redis_cluster.arn
}