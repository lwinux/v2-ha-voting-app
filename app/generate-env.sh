#!/bin/bash
# =============================================================================
# Generate .env file from Terraform outputs
# =============================================================================

set -e

TERRAFORM_DIR="../infra/terraform/env/dev"
ENV_FILE=".env"

echo "🔧 Generating .env file from Terraform outputs..."

# Check if terraform directory exists
if [ ! -d "$TERRAFORM_DIR" ]; then
    echo "❌ Error: Terraform directory not found: $TERRAFORM_DIR"
    exit 1
fi

# Change to terraform directory
cd "$TERRAFORM_DIR"

# Check if terraform state exists
if ! terraform show &>/dev/null; then
    echo "❌ Error: No terraform state found. Please run 'terraform apply' first."
    exit 1
fi

# Get outputs
echo "📊 Fetching Terraform outputs..."
POSTGRES_ADDRESS=$(terraform output -raw postgres_address 2>/dev/null || echo "")
REDIS_ENDPOINT=$(terraform output -raw redis_endpoint 2>/dev/null || echo "")

if [ -z "$POSTGRES_ADDRESS" ] || [ -z "$REDIS_ENDPOINT" ]; then
    echo "❌ Error: Could not fetch required outputs from Terraform"
    echo "   Make sure 'terraform apply' has been run successfully"
    exit 1
fi

# Go back to app directory
cd - > /dev/null

# Generate .env file
cat > "$ENV_FILE" << EOF
# =============================================================================
# V2 HA VOTING APP - ENVIRONMENT VARIABLES
# Generated automatically from Terraform outputs
# Generated at: $(date)
# =============================================================================

# PostgreSQL Configuration (RDS)
POSTGRES_USER=postgres
POSTGRES_PASSWORD=postgres
POSTGRES_DB=postgres
DB_HOST=${POSTGRES_ADDRESS}
DB_PORT=5432

# Redis Configuration (ElastiCache)
REDIS_HOST=${REDIS_ENDPOINT}
REDIS_PORT=6379

# Application Ports
VOTE_PORT=8080
RESULT_PORT=8081
EOF

echo "✅ .env file generated successfully!"
echo "📄 Location: $(pwd)/$ENV_FILE"
echo ""
echo "📋 Configuration:"
echo "   PostgreSQL: ${POSTGRES_ADDRESS}:5432"
echo "   Redis:      ${REDIS_ENDPOINT}:6379"
echo ""
echo "🚀 You can now run: docker-compose up"
