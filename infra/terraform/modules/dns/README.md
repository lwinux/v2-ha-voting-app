# DNS Module

This module manages Route53 DNS records and ACM certificates for the application.

## Features

- ✅ Lookup existing Route53 Hosted Zone (public)
- ✅ Create CNAME record pointing to ALB
- ✅ Request and validate ACM certificate via DNS
- ✅ Support for multiple hosted zones with same name (via zone_id)

## Usage

### Basic Usage (single hosted zone)

```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "example.com"
  domain = {
    dev  = "dev"
    prod = "www"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

### Advanced Usage (multiple zones with same name)

```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "example.com"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Specify exact zone ID
  domain = {
    dev  = "dev"
    prod = "www"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

## Variables

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| dns_zone_name | DNS zone name (e.g., 'example.com') | string | null | no* |
| zone_id | Route53 Hosted Zone ID (for multiple zones) | string | null | no* |
| domain | Domain prefix per workspace | map(string) | {dev="dev", prod="www"} | no |
| alb_dns_name | ALB DNS name for CNAME record | string | - | yes |

*Note: Either `dns_zone_name` or `zone_id` must be provided. Use `zone_id` when multiple zones with the same name exist.

## Outputs

| Name | Description |
|------|-------------|
| zone_id | Route53 hosted zone ID |
| certificate_arn | ACM certificate ARN for HTTPS |
| app_domain | Full application domain name (e.g., dev.example.com) |

## Resources Created

1. **CNAME Record**: Points application domain to ALB
   - Example: `dev.example.com` → `my-alb-123.region.elb.amazonaws.com`
   
2. **ACM Certificate**: SSL/TLS certificate for the application domain
   - Validated automatically via DNS
   - Used by ALB HTTPS listener

3. **DNS Validation Records**: CNAME records for certificate validation
   - Created automatically by AWS ACM
   - Cleaned up after validation completes

## Prerequisites

- Existing Route53 Hosted Zone (public)
- Domain delegated to Route53 nameservers
- Application Load Balancer already created

## Certificate Validation

The module automatically creates DNS validation records and waits for certificate validation to complete (typically 5-10 minutes). No manual intervention required.

## Example: Current Configuration

```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Multiple zones exist
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

This creates:
- DNS record: `lwinux.diogohack.shop` → ALB
- ACM certificate for: `lwinux.diogohack.shop`
- Automatic DNS validation

## Troubleshooting

### Error: "multiple Route 53 Hosted Zones matched"

**Cause**: Multiple hosted zones with the same name exist in Route53.

**Solution**: Use `zone_id` parameter to specify which zone to use:

```terraform
zone_id = "Z08938612OTP6OO74AL1M"
```

To find zone IDs:
```bash
aws route53 list-hosted-zones --query "HostedZones[?Name=='example.com.']"
```

### Certificate validation timeout

**Cause**: Domain not delegated to Route53 or DNS propagation delay.

**Solution**: 
1. Verify domain nameservers point to Route53
2. Wait up to 48 hours for DNS propagation
3. Check validation records in Route53 console

---

**Last Updated**: 2026-02-12
