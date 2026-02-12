variable "vpc_name" {
  description = "The name of the VPC"
  type        = string
}
variable "instance_tenancy" {
  description = "The instance tenancy option for the VPC (default or dedicated)"
  type        = string
}
variable "cidr_block" {
  description = "The CIDR block for the VPC"
  type        = string
}