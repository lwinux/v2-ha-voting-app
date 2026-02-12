variable "subnet_id" {
  description = "The ID of the subnet to associate with the NAT gateway"
  type        = string
}

variable "nat_gw_name" {
  description = "The name to assign to the NAT gateway"
  type        = string
}