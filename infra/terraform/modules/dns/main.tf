# Lookup existing Route53 Hosted Zone
# Use zone_id if provided (for cases with multiple zones with same name)
# Otherwise lookup by dns_zone_name
data "aws_route53_zone" "zone" {
  zone_id      = var.zone_id != null ? var.zone_id : null
  name         = var.zone_id == null ? "${var.dns_zone_name}." : null
  private_zone = var.zone_id == null ? false : null
}

# Create CNAME record pointing to ALB
# Example: lwinux.diogohack.shop -> v2-lwinux-alb-xxx.eu-central-1.elb.amazonaws.com
# Uses workspace name to determine subdomain, falls back to "dev" if workspace not in domain map
resource "aws_route53_record" "app" {
  zone_id = data.aws_route53_zone.zone.zone_id
  name    = "${lookup(var.domain, terraform.workspace, lookup(var.domain, "dev"))}.${data.aws_route53_zone.zone.name}"
  type    = "CNAME"
  ttl     = "300"

  records = [var.alb_dns_name]
}

# Request ACM certificate for the application domain
# Certificate will be validated via DNS automatically
resource "aws_acm_certificate" "cert" {
  domain_name       = aws_route53_record.app.name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# Create DNS validation records for ACM certificate
# AWS Certificate Manager requires these records to prove domain ownership
resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = data.aws_route53_zone.zone.zone_id
}

# Wait for ACM certificate validation to complete
# This ensures the certificate is ready before creating HTTPS listeners
resource "aws_acm_certificate_validation" "cert" {
  certificate_arn         = aws_acm_certificate.cert.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

