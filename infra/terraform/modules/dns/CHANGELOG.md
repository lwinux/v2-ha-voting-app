# DNS Module Changelog

## 2026-02-12 - Zone ID Support

### Added
- ✅ Support for specifying exact `zone_id` parameter
- ✅ Handles multiple hosted zones with same name
- ✅ Comprehensive English comments throughout all files
- ✅ README documentation

### Changed
- **variables.tf**: Added `zone_id` variable (optional)
- **variables.tf**: Made `dns_zone_name` optional when `zone_id` is provided
- **main.tf**: Updated zone lookup to support both `zone_id` and `dns_zone_name`
- **main.tf**: Added detailed English comments for all resources
- **outputs.tf**: Enhanced output descriptions with comments

### Configuration

```terraform
# For single hosted zone (automatic lookup)
dns_zone_name = "example.com"

# For multiple zones with same name (explicit zone_id)
zone_id = "Z08938612OTP6OO74AL1M"
```

### Use Case

**Problem**: AWS account has multiple hosted zones with name "diogohack.shop"
- Zone 1: `/hostedzone/Z08637683JCBTPDQE9SFN` (7 records)
- Zone 2: `/hostedzone/Z08938612OTP6OO74AL1M` (128 records) ✅ Active

**Solution**: Use `zone_id` to explicitly specify Zone 2

### Resources Created

1. **Route53 Data Source**: Lookup existing hosted zone
2. **CNAME Record**: Application domain → ALB
3. **ACM Certificate**: SSL certificate for domain
4. **Validation Records**: DNS records for certificate validation
5. **Certificate Validation**: Wait for validation completion

### Current Deployment

```
Domain: lwinux.diogohack.shop
Zone ID: Z08938612OTP6OO74AL1M
Target: v2-lwinux-alb-360370130.eu-central-1.elb.amazonaws.com
Certificate: Auto-generated and validated via DNS
```

### Testing

After `terraform apply`:
1. Verify DNS: `dig lwinux.diogohack.shop +short`
2. Check HTTPS: `curl -I https://lwinux.diogohack.shop`
3. Verify redirect: `curl -I http://lwinux.diogohack.shop`

### Next Steps

1. Run `terraform plan` to review changes
2. Run `terraform apply` to create DNS records and certificate
3. Wait 5-10 minutes for certificate validation
4. Test HTTPS access

---

**Author**: Terraform Configuration Team
**Date**: 2026-02-12
