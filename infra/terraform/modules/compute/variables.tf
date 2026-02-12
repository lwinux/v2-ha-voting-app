variable "instances" {
  description = "list of instances that should be created"
  type = list(object({
    name = string
    subnet_id = string
    associate_public_ip_address = bool
    security_group_ids          = list(string)
  }))
}
variable "instance_type" {
    description = "type of instance"
    default = "t3.micro"
    type = string
}

variable "key_name" {
  description = "name of the key used for connecting to instances"
  type        = string
}
variable "user_data" {
  description = "User data script for instances"
  type        = string
  default     = ""
}