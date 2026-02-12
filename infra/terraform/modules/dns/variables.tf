variable "zone_name" {
  description = "Private hosted zone name, e.g. internal.ha-voting-app.local"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID to associate the private hosted zone with"
  type        = string
}

variable "alb" {
  description = "ALB target for alias records. Set to null if not needed."
  type = object({
    dns_name = string
    zone_id  = string
    records  = set(string) # subdomain labels, e.g. ["app", "api"]
  })
  default = null
}

variable "nlb" {
  description = "NLB target for alias records. Set to null if not needed."
  type = object({
    dns_name = string
    zone_id  = string
    records  = set(string) # subdomain labels, e.g. ["backend-tcp"]
  })
  default = null
}
