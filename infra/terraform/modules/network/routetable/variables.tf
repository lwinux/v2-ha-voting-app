variable "vpc_id" {
  type = string
}

variable "rt_name" {
  type = string
}

variable "type" {
  type = string
  validation {
    condition     = contains(["public", "private"], var.type)
    error_message = "type must be public or private"
  }
}
variable "cidr_block" {
  type    = string
  default = "0.0.0.0/0"
}

variable "igw_id" {
  type    = string
  default = null
}

variable "nat_gateway_id" {
  type    = string
  default = null
}
