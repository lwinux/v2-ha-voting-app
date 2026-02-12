### Terraform Bootstrap Module

## What Does This Do?

Creates an S3 bucket to store Terraform state files with proper security and locking. This is the foundation for managing infrastructure as code.

## Why This Approach?

We're using **HashiCorp's new S3 backend method** ([official docs](https://developer.hashicorp.com/terraform/language/backend/s3)) which simplifies state locking.

### Old vs New Method

**Before (Deprecated):**
- Required DynamoDB table for state locking
- Two AWS services to manage (S3 + DynamoDB)
- More complex setup

**Now (Current):**
- Still uses DynamoDB for state locking (best practice)
- Or run without locking (simpler but risky for teams)
- Use `dynamodb_table` parameter for locking

### Key Features

- ✅ S3 state storage (DynamoDB optional for locking)
- ✅ Bucket versioning for state recovery
- ✅ Encryption at rest (AES256)
- ✅ Public access completely blocked
- ✅ Access restricted to your AWS account only

## Files in This Module

```
bootstrap/
├── main.tf              # Creates S3 bucket with security settings
├── variables.tf         # Configuration variables
├── outputs.tf           # Bucket info for other modules
├── backend.tf           # Remote backend config (initially commented out)
├── backend.tfvars       # Your configuration values (from .env file)
└── README.md           # This documentation
```

**Reference:** `s3_bucket_permission.json` contains example IAM policy from HashiCorp docs

## What Gets Created

When you apply this module:

1. **S3 Bucket** for state storage
   - Name format: `{prefix}-tfstate-{random-suffix}`
   - Versioning: ✅ Enabled (can recover old states)
   - Encryption: ✅ AES256 (data encrypted at rest)
   - Public Access: ❌ Completely blocked

2. **Bucket Policy** for access control
   - Restricted to your AWS account only
   - Supports `.tflock` files for the new locking method
   - Allows read/write on state files
   - Allows delete on lockfiles (needed for lock cleanup)

## Configuration

### Required Variables

Edit `backend.tfvars` with your values:

```hcl
region         = "your-aws-region"      
prefix         = "your-prefix"          
project_name   = "your-project"         
environment    = "dev"                  
aws_account_id = "your-account-id"   
```

> **Note:** These values are sourced from your `.env` file

### Security

The bucket is locked down to **your AWS account only**:
- Only IAM users/roles in your account can access the state
- No cross-account access
- No public access whatsoever

## How to Use

### Step 1: Initial Setup (Creates the S3 Bucket)

```bash
# Navigate to bootstrap directory
cd infra/terraform/bootstrap

# Initialize Terraform
terraform init

# Check what will be created
terraform plan -var-file=backend.tfvars

# Create the S3 bucket
terraform apply -var-file=backend.tfvars

# Save the bucket name - you'll need it next
terraform output s3_bucket_name
```

The output will show something like: `your-prefix-tfstate-a1b2c3d4`

**Important:** Write down this bucket name!

### Step 2: Move State to S3 (Optional but Recommended)

After creating the bucket, move the state file to S3:

1. **Edit `backend.tf`** - uncomment the code and update the bucket name:
   ```hcl
   terraform {
     backend "s3" {
       bucket       = "your-prefix-tfstate-a1b2c3d4"  # From step 1
       key          = "project-name/bootstrap/terraform.tfstate"
       region       = "your-region"
       encrypt      = true
       # dynamodb_table = "terraform-locks"  # Optional: for state locking
     }
   }
   ```

2. **Migrate the state:**
   ```bash
   terraform init -migrate-state
   ```

3. Type `yes` when asked to copy state to the new backend

Now your state is safely stored in S3 with locking!

## Available Outputs

After running `terraform apply`, you can get:

```bash
terraform output s3_bucket_name    # The bucket name
terraform output s3_bucket_arn     # The bucket ARN
terraform output s3_bucket_region  # Where it was created
terraform output backend_config    # Full backend config
```

### Using in Other Modules

Other Terraform modules can reference this bucket:

```hcl
data "terraform_remote_state" "bootstrap" {
  backend = "s3"
  config = {
    bucket = "your-bucket-name"
    key    = "project/bootstrap/terraform.tfstate"
    region = "your-region"
  }
}

# Then use: data.terraform_remote_state.bootstrap.outputs.s3_bucket_name
```

## Security Features

### What's Protected

- ✅ **Versioning** - Can recover deleted or corrupted state files
- ✅ **Encryption** - All data encrypted with AES256
- ✅ **No Public Access** - Bucket is completely private
- ✅ **Account Lock** - Only your AWS account can access it

### How Locking Works (Optional)

For state locking, Terraform uses DynamoDB:
- Add a DynamoDB table with `LockID` as primary key
- Prevents concurrent modifications
- Automatically managed by Terraform
- Recommended for team environments

Without locking, only one person should run Terraform at a time.

## AWS Permissions Needed

Your IAM user or role needs these S3 permissions:

- Create and configure S3 buckets
- Set bucket versioning
- Configure encryption
- Manage bucket policies
- Block public access settings

If you get "Access Denied" errors, ask your AWS admin for these permissions.

## Common Issues

### "Access Denied" Error
**Problem:** Can't create or access the bucket

**Solutions:**
1. Check your AWS credentials: `aws sts get-caller-identity`
2. Verify your AWS account ID is correct in `backend.tfvars`
3. Make sure you have the required permissions

### "Bucket Already Exists" Error
**Problem:** Bucket name is taken

**Solution:** Run `terraform apply` again - it generates a new random suffix

### "Error Locking State" 
**Problem:** Can't acquire state lock

**Solutions:**
1. Wait a few minutes - someone else might be running Terraform
2. If stuck, check S3 for `.tflock` files and delete if stale
3. Command: `aws s3 ls s3://your-bucket/ --recursive | grep tflock`

## Adding State Locking (Recommended for Teams)

If you want state locking with DynamoDB:

1. Create a DynamoDB table with `LockID` as the partition key
2. In your backend config:
   - Add `dynamodb_table = "terraform-locks"`
3. Run `terraform init -reconfigure`
4. Now concurrent runs are prevented automatically

## Learn More

- [HashiCorp S3 Backend Docs](https://developer.hashicorp.com/terraform/language/backend/s3) - Official documentation
- [S3 State Locking](https://developer.hashicorp.com/terraform/language/backend/s3#state-locking) - How the new locking works
- [S3 Versioning Guide](https://docs.aws.amazon.com/AmazonS3/latest/userguide/manage-versioning-examples.html) - AWS documentation

## Requirements

- Terraform >= 1.5.0
- AWS Provider >= 5.0
- Valid AWS credentials configured

---

**Built with HashiCorp's latest best practices** | Last updated: Feb 2026
