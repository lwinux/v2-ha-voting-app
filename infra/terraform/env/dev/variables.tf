variable "project_name" {
  description = "name of the project (used for naming resources)"
  type        = string
  default     = "v2-ha-voting-app"
}

variable "aws_region" {
  description = "AWS region to deploy resources in"
  type        = string
  default     = "eu-central-1"
}

variable "prefix" {
  description = "Prefix for resource names"
  type        = string
  default     = "v2-lwinux-"
}

variable "key_name" {
  description = "name of the key used for connecting to instances"
  type        = string
  default     = "alex-frankfurt-key"
}

variable "my_ip_cidr" {
  description = "CIDR block for my IP"
  type        = string
  default     = "0.0.0.0/0" # Replace with your actual IP CIDR for better security
}

variable "subnets" {
  description = "Subnet configuration"
  type = map(object({
    cidr_block  = string
    subnet_name = string
    az          = string
  }))
}

variable "vpc" {
  description = "VPC configuration"
  type = object({
    name             = string
    cidr_block       = string
    instance_tenancy = string
  })
}
variable "igw" {
  description = "Internet Gateway name"
  type        = string
  default     = "v2-ha-voting-app-igw"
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


variable "environment" {
  description = "Environment (development, staging, production)"
  type        = string
  default     = "dev"
}

variable "ec2_key1" {
  description = "First SSH public key"
  type        = string
}

variable "ec2_key2" {
  description = "Second SSH public key"
  type        = string
}

variable "ec2_key3" {
  description = "Third SSH public key"
  type        = string
}

