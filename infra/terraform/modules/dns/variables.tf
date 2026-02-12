variable "dns_zone_name" {
  description = "DNS zone name (e.g., 'example.com'). Not used if zone_id is specified."
  type        = string
  default     = null
}

variable "zone_id" {
  description = "Route53 Hosted Zone ID (optional). Use this when multiple zones with the same name exist."
  type        = string
  default     = null
}

variable "domain" {
  description = "Domain prefix per workspace (e.g., {dev = 'dev', prod = 'www'})"
  type        = map(string)
  default = {
    default = "dev"  # Default workspace maps to dev subdomain
    dev     = "dev"
    prod    = "www"
  }
}

variable "alb_dns_name" {
  description = "ALB DNS name for CNAME record"
  type        = string
}