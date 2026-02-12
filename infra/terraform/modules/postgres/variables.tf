variable "name" {
  description = "The name of the RDS instance."
  type        = string
  
}

variable "db_subnet_group_name" {
  description = "The name of the DB subnet group to use for the RDS instance."
  type        = string
  
}

variable "engine_version" {
  description = "The version of the database engine to use."
  type        = string
  default     = "18.1"
}

variable "instance_class" {
  description = "The instance class for the RDS instance."
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "The allocated storage in gigabytes for the RDS instance."
  type        = number
  default     = 20
}

variable "username" {
  description = "The username for the database."
  type        = string
}

variable "password" {
  description = "The password for the database."
  type        = string
  sensitive   = true
}

variable "db_name" {
  description = "The name of the database to create."
  type        = string
  default     = "mydb"
}

variable "multi_az" {
  description = "Specifies if the RDS instance is a Multi-AZ deployment."
  type        = bool
  default     = false
}

variable "backup_retention_period" {
  description = "The number of days to retain backups for."
  type        = number
  default     = 1 #set higher for production
}

variable "deletion_protection" {
  description = "Whether to enable deletion protection for the RDS instance."
  type        = bool
  default     = false #set true for production
}

variable "private_subnet_ids" {
  description = "The list of private subnet IDs for the RDS instance."
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "The list of security group IDs to associate with the RDS instance."
  type        = list(string)
  default     = []
}