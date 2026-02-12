# DNS Module Configuration Guide for v2-ha-voting-app

**Date:** 2026-02-12  
**Project:** v2-ha-voting-app  
**Goal:** Configure public domain with HTTPS for voting application

---

## 📋 Table of Contents

1. [Initial Situation](#initial-situation)
2. [Problems and Solutions](#problems-and-solutions)
3. [Final Configuration](#final-configuration)
4. [Architecture](#architecture)
5. [Verification Commands](#verification-commands)
6. [Lessons and Best Practices](#lessons-and-best-practices)

---

## 🎯 Initial Situation

### What we had:
- ✅ AWS infrastructure fully deployed (VPC, EC2, ALB, NLB, RDS, Redis)
- ✅ Application accessible via ALB DNS: `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- ✅ Domain `diogohack.shop` in Route53
- ❌ No friendly domain and HTTPS

### What we wanted:
- Access via domain: `lwinux.diogohack.shop`
- HTTPS with automatic certificate
- HTTP → HTTPS redirect
- Path-based routing for different application parts

---

## ❌ Problems and Solutions

### Problem #1: Multiple Hosted Zones with Same Name

**Error:**
```
Error: multiple Route 53 Hosted Zones matched; 
use additional constraints to reduce matches to a single Route 53 Hosted Zone
```

**Root Cause:**
There were **two public zones** `diogohack.shop` in AWS:
- Zone 1: `Z08637683JCBTPDQE9SFN` (7 records - almost empty)
- Zone 2: `Z08938612OTP6OO74AL1M` (128 records - working zone) ✅

**Solution:**
Added `zone_id` parameter to DNS module for explicit zone specification.

**Changes in `modules/dns/variables.tf`:**
```terraform
variable "zone_id" {
  description = "Route53 Hosted Zone ID (optional). Use this when multiple zones with the same name exist."
  type        = string
  default     = null
}
```

**Changes in `modules/dns/main.tf`:**
```terraform
data "aws_route53_zone" "zone" {
  zone_id      = var.zone_id != null ? var.zone_id : null
  name         = var.zone_id == null ? "${var.dns_zone_name}." : null
  private_zone = var.zone_id == null ? false : null
}
```

**Usage in `env/dev/main.tf`:**
```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Explicitly specify working zone
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

---

### Problem #2: Terraform workspace "default" instead of "dev"

**Error:**
```
Error: Error in function call
Call to function "lookup" failed: lookup failed to find key "default"
terraform.workspace is "default"
var.domain is map of string with 2 elements (dev, prod)
```

**Root Cause:**
Terraform was running in workspace "default", but the `domain` map only had keys `{dev, prod}`.

**Solution:**
Added fallback to `lookup()` and "default" key to map.

**Changes in `modules/dns/main.tf`:**
```terraform
# Before fix:
name = "${lookup(var.domain, terraform.workspace)}.${data.aws_route53_zone.zone.name}"

# After fix (with fallback):
name = "${lookup(var.domain, terraform.workspace, lookup(var.domain, "dev"))}.${data.aws_route53_zone.zone.name}"
```

**And added to `modules/dns/variables.tf`:**
```terraform
variable "domain" {
  default = {
    default = "dev"  # Workspace "default" uses subdomain "dev"
    dev     = "dev"
    prod    = "www"
  }
}
```

**Now works in any workspace!**

---

### Problem #3: A-record vs CNAME Conflict

**Error #1 (attempting to create CNAME):**
```
Error: creating Route53 Record: RRSet of type CNAME with DNS name lwinux.diogohack.shop. 
is not permitted as it conflicts with other records with the same DNS name
```

**Root Cause:**
Route53 already had an A-record (alias) `lwinux.diogohack.shop`, and Terraform tried to create CNAME with the same name. By DNS rules this is impossible.

**Attempted Solution:**
Deleted A-record in Route53 → Terraform created CNAME

**Error #2 (after removing from state):**
```
Error: Tried to create resource record set [name='lwinux.diogohack.shop.', type='CNAME'] 
but it already exists
```

**Root Cause:**
CNAME was already created in Route53 on previous apply, but we removed it from Terraform state. Terraform tried to create it again.

**Final Solution:**
```bash
# Imported existing CNAME record into Terraform state
terraform import module.dns.aws_route53_record.app Z08938612OTP6OO74AL1M_lwinux.diogohack.shop._CNAME
```

---

### Problem #4: Unvalidated ACM Certificate

**Error:**
```
Error: creating ELBv2 Listener: api error UnsupportedCertificate: 
The certificate must have a fully-qualified domain name, 
a supported signature, and a supported key size.
```

**Root Cause:**
- ACM certificate created but NOT validated (status: PENDING_VALIDATION)
- DNS validation records were not created due to A-record conflict
- ALB listener cannot use unvalidated certificate

**Solution:**
1. Cleaned state from partially created resources
2. Deleted unvalidated certificates in AWS Console
3. Imported CNAME record
4. Applied resources step-by-step with `-target`:
   ```bash
   terraform apply -target=module.dns.aws_acm_certificate.cert
   terraform apply -target=module.dns.aws_route53_record.cert_validation
   terraform apply  # Rest
   ```

---

### Problem #5: Circular Dependency with for_each

**Error:**
```
Error: Invalid for_each argument
aws_acm_certificate.cert.domain_validation_options is known only after apply
```

**Root Cause:**
`cert_validation` resource uses `for_each` based on certificate attribute which doesn't exist yet.

**Solution:**
Used step-by-step apply with `-target`:
1. First created certificate
2. Then created validation records (now certificate is known)
3. Then everything else

---

## ✅ Final Configuration

### DNS Module Structure

```
modules/dns/
├── main.tf          - Core logic (data source, records, ACM)
├── variables.tf     - Input parameters (zone_id, domain, alb_dns_name)
├── outputs.tf       - Output values (zone_id, certificate_arn, app_domain)
├── README.md        - Module documentation
└── CHANGELOG.md     - Change history
```

### Key Parameters

**In `env/dev/main.tf`:**
```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Specific zone (2 zones exist)
  domain = {
    dev  = "lwinux"   # dev workspace → lwinux.diogohack.shop
    prod = "lwinux"   # prod workspace → lwinux.diogohack.shop
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

### What the Module Creates

1. **CNAME record:**
   ```
   lwinux.diogohack.shop → CNAME → v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com
   TTL: 300
   ```

2. **ACM certificate:**
   ```
   Domain: lwinux.diogohack.shop
   ARN: arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b
   Validation: DNS (automatic)
   Status: ISSUED (after 5-10 minutes)
   ```

3. **DNS validation records:**
   ```
   _xxxxxxxxx.lwinux.diogohack.shop → CNAME → _xxxxx.acm-validations.aws
   TTL: 60
   ```

### HTTPS Configuration

**HTTPS Listener (port 443):**
```terraform
resource "aws_lb_listener" "alb_https" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"
  certificate_arn   = module.dns.certificate_arn  # From DNS module

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vote_tg.arn
  }
}
```

**HTTP Redirect (port 80 → 443):**
```terraform
resource "aws_lb_listener" "alb_http_redirect" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
```

**Path-based routing rules:**
```terraform
# /result → result target group
resource "aws_lb_listener_rule" "result_path" {
  listener_arn = aws_lb_listener.alb_https.arn
  priority     = 100
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.result_tg.arn
  }
  
  condition {
    path_pattern {
      values = ["/result", "/result/*"]
    }
  }
}

# /projects/ironhack/voting-app → vote target group
resource "aws_lb_listener_rule" "ironhack_voting" {
  listener_arn = aws_lb_listener.alb_https.arn
  priority     = 50
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vote_tg.arn
  }
  
  condition {
    host_header {
      values = ["lwinux.diogohack.shop", "diogohack.shop"]
    }
  }
  
  condition {
    path_pattern {
      values = ["/projects/ironhack/voting-app*"]
    }
  }
}
```

---

## 🏗️ Architecture

### DNS and SSL Diagram

```
Internet
    ↓
[Domain Registrar]
    ↓ (NS records delegated to Route53)
Route53 Hosted Zone: diogohack.shop (Z08938612OTP6OO74AL1M)
    ├─ CNAME: lwinux.diogohack.shop → ALB DNS
    └─ CNAME: _xxxxx.lwinux.diogohack.shop → ACM validation
    ↓
AWS Certificate Manager (ACM)
    └─ Certificate: lwinux.diogohack.shop (ISSUED)
    ↓
Application Load Balancer (ALB)
    ├─ HTTPS Listener (port 443) + ACM Certificate
    │   ├─ Default → Vote Target Group
    │   ├─ /result/* → Result Target Group
    │   └─ /projects/ironhack/voting-app* → Vote Target Group
    │
    └─ HTTP Listener (port 80) → Redirect to HTTPS
    ↓
Target Groups
    ├─ vote_tg (port 8080) → Frontend Instances
    ├─ result_tg (port 8081) → Frontend Instances
    └─ backend_tg (port 8080) → Worker Instances (via NLB)
```

### Routing Table

| URL | Protocol | Destination |
|-----|----------|-------------|
| `http://lwinux.diogohack.shop` | HTTP | → Redirect to HTTPS (301) |
| `https://lwinux.diogohack.shop/` | HTTPS | → Vote app (port 8080) |
| `https://lwinux.diogohack.shop/result` | HTTPS | → Result app (port 8081) |
| `https://lwinux.diogohack.shop/projects/ironhack/voting-app` | HTTPS | → Vote app (port 8080) |

---

## 🔧 Deployment Process (Step-by-Step)

### Step 1: Check Existing Zones

```bash
# Find all zones for diogohack.shop
aws route53 list-hosted-zones --query "HostedZones[?Name=='diogohack.shop.']" --output table

# Result:
# Zone 1: Z08637683JCBTPDQE9SFN (7 records)
# Zone 2: Z08938612OTP6OO74AL1M (128 records) ← Working zone
```

### Step 2: Configure Module with zone_id

```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Explicitly specify zone
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

### Step 3: Remove Conflicting A-record

**Problem:** Route53 had an A-record `lwinux.diogohack.shop` blocking CNAME creation.

**Solution:** Deleted A-record via AWS Console.

### Step 4: Clean State from Partially Created Resources

```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/infra/terraform/env/dev

# Remove partially created resources
terraform state rm module.dns.aws_acm_certificate.cert
terraform state rm module.dns.aws_acm_certificate_validation.cert
terraform state rm module.dns.aws_route53_record.app
terraform state rm 'module.dns.aws_route53_record.cert_validation["lwinux.diogohack.shop"]'
terraform state rm aws_lb_listener.alb_http_redirect
```

### Step 5: Import Existing CNAME Record

```bash
# CNAME was created on previous apply, imported it
terraform import module.dns.aws_route53_record.app Z08938612OTP6OO74AL1M_lwinux.diogohack.shop._CNAME
```

### Step 6: Step-by-Step Apply with -target

```bash
# 1. Create ACM certificate
terraform apply -target=module.dns.aws_acm_certificate.cert -auto-approve

# 2. Create validation records and wait for validation (5-10 minutes)
terraform apply -target=module.dns.aws_route53_record.cert_validation \
                -target=module.dns.aws_acm_certificate_validation.cert

# 3. Create HTTPS listeners and rules
terraform apply
```

---

## 📊 Final Outputs

```bash
terraform output
```

**Result:**
```
alb_arn = "arn:aws:elasticloadbalancing:eu-central-1:686699774218:loadbalancer/app/v2-lwinux--alb/6c5343c70a0a1a3e"
alb_dns_name = "v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com"
alb_zone_id = "Z215JYRZR1TBD5"
app_domain = "lwinux.diogohack.shop"
certificate_arn = "arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b"
dns_zone_id = "Z08938612OTP6OO74AL1M"

# ... other outputs ...
```

---

## 🔍 Verification Commands

### DNS Verification

```bash
# 1. Check CNAME record
dig lwinux.diogohack.shop +short
# Expected: v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com

# 2. Check NS delegation
dig diogohack.shop NS +short
# Should show AWS nameservers

# 3. List all records for lwinux
aws route53 list-resource-record-sets \
  --hosted-zone-id Z08938612OTP6OO74AL1M \
  --query "ResourceRecordSets[?contains(Name, 'lwinux')]"
```

### ACM Certificate Verification

```bash
# Check certificate status
aws acm describe-certificate \
  --certificate-arn arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b \
  --region eu-central-1 \
  --query 'Certificate.{Status:Status,Domain:DomainName,ValidationStatus:DomainValidationOptions[0].ValidationStatus}'

# Expected result:
# Status: ISSUED
# Domain: lwinux.diogohack.shop
# ValidationStatus: SUCCESS
```

### HTTPS Verification

```bash
# 1. Check HTTPS availability
curl -I https://lwinux.diogohack.shop
# Expected: HTTP/2 200 OK (no SSL errors)

# 2. Check HTTP redirect
curl -I http://lwinux.diogohack.shop
# Expected: 
# HTTP/1.1 301 Moved Permanently
# Location: https://lwinux.diogohack.shop/

# 3. Check path routing
curl -I https://lwinux.diogohack.shop/result
# Should route to result target group

# 4. Check Ironhack path
curl -I https://lwinux.diogohack.shop/projects/ironhack/voting-app
# Should route to vote target group
```

### Browser Verification

```
https://lwinux.diogohack.shop/              → Vote app
https://lwinux.diogohack.shop/result        → Result app
http://lwinux.diogohack.shop                → Redirect to HTTPS
```

---

## 📝 Lessons and Best Practices

### ✅ What We Did Right:

1. **Used zone_id variable** for multiple zones scenario
2. **Added fallback to lookup()** to work in any workspace
3. **Imported existing resources** instead of recreating them
4. **Used -target** to resolve circular dependencies
5. **HTTPS by default** with automatic HTTP → HTTPS redirect
6. **ACM automatic validation** via DNS (no manual work needed)
7. **Detailed English comments** for future understanding
8. **Modular structure** - DNS extracted to separate module
9. **Code sections** - code divided into logical blocks with comments

### ⚠️ What Could Be Improved:

1. **A-record alias instead of CNAME** for ALB (AWS best practice):
   - Faster resolution
   - Free (CNAME queries are charged)
   - Can use on apex domain (diogohack.shop)

2. **Workspace management** - use named workspaces (dev, prod) instead of "default"

3. **Terraform state locking** - ensure DynamoDB is used for locking

4. **Certificate monitoring** - configure CloudWatch alerts for expiration (ACM auto-renews, but still)

### 🎓 Important Technical Details:

**Why CNAME conflicts with A-record:**
- DNS standard RFC 1034: CNAME record cannot coexist with other record types for same name
- Exception: DNSSEC records (RRSIG, NSEC)

**Why ACM requires validation:**
- AWS must verify you own the domain
- DNS validation - automatic method (creates temporary CNAME records)
- Email validation - alternative (requires manual confirmation)

**Why Terraform waits for validation:**
- `aws_acm_certificate_validation` - meta-resource
- Blocks apply until ISSUED status received
- Default timeout: 45 minutes

**for_each with unknown values:**
- Terraform cannot create resource with `for_each` if keys unknown before apply
- Solution: either static keys, or step-by-step apply with `-target`

---

## 🎯 Future Deployment Checklist

### Before apply:

- [ ] Check existing Hosted Zones (aws route53 list-hosted-zones)
- [ ] Check conflicting DNS records in Route53 Console
- [ ] Ensure domain is delegated to Route53 NS servers
- [ ] Check terraform workspace (terraform workspace show)
- [ ] Check AWS credentials (aws sts get-caller-identity)
- [ ] Backup tfstate from S3 (just in case)

### During apply:

- [ ] Use `-target` for step-by-step creation (if needed)
- [ ] Don't interrupt process during ACM validation (5-10 minutes)
- [ ] Monitor status in AWS Console (Certificate Manager)

### After apply:

- [ ] Check DNS resolution (dig)
- [ ] Check HTTPS availability (curl or browser)
- [ ] Check HTTP redirect
- [ ] Check path-based routing
- [ ] Check SSL certificate in browser (should be valid)
- [ ] Update documentation

---

## 📁 Modified Files

### DNS Module:

```
modules/dns/main.tf          ✅ Added zone_id lookup, English comments
modules/dns/variables.tf     ✅ Added zone_id variable, workspace fallback
modules/dns/outputs.tf       ✅ Improved descriptions
modules/dns/README.md        ✅ New - full documentation
modules/dns/CHANGELOG.md     ✅ New - change history
```

### Environment:

```
env/dev/main.tf              ✅ Added zone_id, sections, English comments
env/dev/outputs.tf           ✅ Added DNS outputs, sections
env/dev/variables.tf         ✅ Removed unused alb_records variable
env/dev/CHANGES.md           ✅ New - change documentation
```

---

## 🚀 Final Deployment Commands

```bash
# Navigate to directory
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/infra/terraform/env/dev

# Ensure in aws-vault (if not - run)
aws-vault exec ironhack --duration=4h

# Check workspace
terraform workspace show

# Apply changes step-by-step
terraform apply -target=module.dns.aws_acm_certificate.cert -auto-approve
terraform apply -target=module.dns.aws_route53_record.cert_validation \
                -target=module.dns.aws_acm_certificate_validation.cert
terraform apply

# Or simply (if state is clean):
terraform apply
```

---

## 🐛 Troubleshooting

### Error: "multiple Route 53 Hosted Zones matched"
**Solution:** Add `zone_id` parameter

### Error: "CNAME conflicts with other records"
**Solution:** Delete conflicting A/AAAA/MX record

### Error: "UnsupportedCertificate"
**Solution:** Wait for certificate validation (5-10 minutes)

### Error: "Invalid for_each argument"
**Solution:** Use step-by-step apply with `-target`

### Error: "lookup failed to find key"
**Solution:** Add key to domain map or use fallback

---

## 📊 Resources and Links

### AWS Resources:
- Hosted Zone: `Z08938612OTP6OO74AL1M` (diogohack.shop)
- Certificate: `arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b`
- ALB: `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- Region: `eu-central-1` (Frankfurt)

### Terraform Resources:
- S3 Backend: `lwinux-tfstate-1631b374`
- State Key: `v2-ha-voting-app/dev/terraform.tfstate`
- Workspace: `default` (used as dev)

### Application URLs:
- Vote app: `https://lwinux.diogohack.shop/`
- Result app: `https://lwinux.diogohack.shop/result`
- Ironhack path: `https://lwinux.diogohack.shop/projects/ironhack/voting-app`

---

## 💰 Cost Breakdown

### New Resources (added today):
- ACM Certificate: **$0/month** (free)
- Route53 queries: **~$0.40/month** for 1M queries
- Route53 Hosted Zone: **$0.50/month** (already existed)

### Total Infrastructure:
- 4 EC2 instances: ~$50-80/month
- 2 NAT Gateways: ~$65/month
- ALB + NLB: ~$20/month
- RDS PostgreSQL: ~$15-30/month
- ElastiCache Redis: ~$15-20/month
- **TOTAL: ~$165-215/month**

---

## 🎓 Key Takeaways

### Key Points:

1. **AWS can have multiple zones with same name** - always check zone_id
2. **DNS records have strict rules** - CNAME doesn't mix with other types
3. **ACM validation takes time** - 5-10 minutes for DNS validation
4. **Terraform state is critical** - clean state from partial resources on errors
5. **Step-by-step apply is useful** - `-target` solves circular dependency issues
6. **Workspace naming matters** - use named workspaces (dev, prod)
7. **English comments** - standard in production code
8. **Modularity** - DNS extracted to separate module for reusability

### What Works:

✅ Domain: `lwinux.diogohack.shop`  
✅ HTTPS with valid certificate  
✅ Automatic HTTP → HTTPS redirect  
✅ Path-based routing (/result, /projects/ironhack/voting-app)  
✅ High availability (multi-AZ)  
✅ Security groups configured  
✅ Backend isolated in private subnets  

---

## 🔮 Next Steps

### Possible Improvements:

1. **Switch to A-record alias** instead of CNAME (better for ALB)
2. **Add prod environment** (separate workspace)
3. **Configure CloudFront** for CDN (optional)
4. **Add WAF** for attack protection (optional)
5. **Setup monitoring** (CloudWatch alarms for ALB, certificate)
6. **Create prod workspace** for production deployment
7. **Add CI/CD** for automatic deployment

### For Production:

- [ ] Change RDS password from "postgres" to strong password
- [ ] Restrict `my_ip_cidr` from 0.0.0.0/0 to specific IP
- [ ] Enable deletion protection on critical resources
- [ ] Configure RDS backups
- [ ] Add CloudWatch logs
- [ ] Configure stricter SSL policy (ELBSecurityPolicy-TLS13)

---

## 📞 Contacts and Links

**AWS Console:**
- Route53: https://console.aws.amazon.com/route53
- Certificate Manager: https://console.aws.amazon.com/acm
- EC2 Load Balancers: https://console.aws.amazon.com/ec2/v2/home?region=eu-central-1#LoadBalancers

**Documentation:**
- Terraform AWS Provider: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
- ACM DNS Validation: https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html
- Route53 Alias vs CNAME: https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html

---

**Created:** 2026-02-12  
**Author:** Terraform Configuration Team  
**Project:** v2-ha-voting-app  
**Status:** ✅ DNS and HTTPS configured and working
