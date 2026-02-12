# Terraform Environment Configuration

## Modules

### Redis Module

**Location:** `../../modules/redis`

ElastiCache Redis cluster for session caching and message queue.

**Properties:**
- Engine: Redis 7.1
- Instance: `cache.t3.micro` (single node)
- Network: Private subnets across 2 AZs
- Access: Security group-based (frontend + backend SGs)

**Outputs:**
- `redis_endpoint` - Primary endpoint address
- `redis_port` - Connection port (6379)
- `redis_connection_string` - Full connection string
- `redis_security_group_id` - SG ID for additional rules
- `redis_arn` - Resource ARN

**Integration:**

Add to `main.tf`:
```hcl
module "redis" {
  source = "../../modules/redis"
  
  prefix       = var.prefix
  project_name = var.project_name
  environment  = "dev"
  vpc_id       = module.aws_vpc.vpc_id
  
  private_subnet_ids = [
    module.aws_subnet["private_a"].subnet_id,
    module.aws_subnet["private_b"].subnet_id
  ]
  
  ec2_security_group_ids = [
    aws_security_group.frontend.id,
    aws_security_group.backend.id
  ]
  
  depends_on = [module.aws_subnet]
}
```

Add to `outputs.tf`:
```hcl
output "redis_endpoint" {
  value = module.redis.redis_endpoint
}

output "redis_connection_string" {
  value = module.redis.redis_connection_string
}
```

**Next Steps:**
1. Add module block to `dev/main.tf`
2. Export outputs in `dev/outputs.tf`
3. Run `terraform init` to download providers
4. Run `terraform plan` to verify configuration
5. Test connectivity from EC2 instances after apply