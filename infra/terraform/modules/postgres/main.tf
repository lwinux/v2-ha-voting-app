module "rds" {
  source  = "terraform-aws-modules/rds/aws"
  version = "~> 6.0"

  identifier = var.name

  engine         = "postgres"
  engine_version = var.engine_version
  family         = "postgres18"

  instance_class    = var.instance_class
  allocated_storage = var.allocated_storage

  db_name  = var.db_name
  username = var.username

  manage_master_user_password = false
  password = var.password

#   db_subnet_group_name = var.db_subnet_group_name

  port = 5432

  multi_az               = var.multi_az
  backup_retention_period = var.backup_retention_period

  deletion_protection = var.deletion_protection
  create_db_subnet_group = true
  # Ops defaults
  storage_encrypted = true

  publicly_accessible = false

  vpc_security_group_ids = var.security_group_ids
  subnet_ids             = var.private_subnet_ids

  skip_final_snapshot = true #set false in production
}
