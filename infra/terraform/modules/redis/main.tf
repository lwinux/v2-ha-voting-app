# =============================================================================
# TERRAFORM REDIS MODULE
# Creates AWS ElastiCache Redis instance
# =============================================================================

# Subnet group для Redis
resource "aws_elasticache_subnet_group" "db_subnet_group" {
  name       = "${var.prefix}${var.project_name}-redis-subnet-group"
  subnet_ids = var.private_subnet_ids
  
  tags = {
    Name        = "${var.prefix}-${var.project_name}-redis-subnet-group"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_security_group" "redis_sg" {
  name        = "${var.prefix}${var.project_name}-redis-sg"
  description = "Security group for Redis ElastiCache cluster"
  vpc_id      = var.vpc_id
  

  ingress {
    description     = "Redis port from application servers"
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = var.ec2_security_group_ids
  }
  
  
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  tags = {
    Name        = "${var.prefix}${var.project_name}-redis-sg"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_elasticache_cluster" "redis_cluster" {
  cluster_id      = "${var.prefix}${var.project_name}-redis-cluster"
  engine          = "redis"
  engine_version  = "7.1"
  port            = 6379
  node_type       = "cache.t3.micro"
  num_cache_nodes = 1
  
   
  security_group_ids = [aws_security_group.redis_sg.id]
  
  subnet_group_name = aws_elasticache_subnet_group.db_subnet_group.name
  
  tags = {
    Name        = "${var.prefix}${var.project_name}-redis-cluster"
    Environment = var.environment
    Project     = var.project_name
  }
}