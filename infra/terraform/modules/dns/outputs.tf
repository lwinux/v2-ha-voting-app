# Route53 Hosted Zone ID
# Used for creating additional DNS records or reference
output "zone_id" {
  description = "Route53 hosted zone ID"
  value       = data.aws_route53_zone.zone.zone_id
}

# ACM Certificate ARN
# Used by ALB HTTPS listeners for SSL/TLS termination
output "certificate_arn" {
  description = "ACM certificate ARN for HTTPS"
  value       = aws_acm_certificate.cert.arn
}

# Full application domain name
# Example: lwinux.diogohack.shop
output "app_domain" {
  description = "Full application domain name with subdomain"
  value       = aws_route53_record.app.name
}