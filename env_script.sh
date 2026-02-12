#!/bin/bash

# setup-env.sh - Complete environment setup script

# 1. Create secrets directory if it doesn't exist
SECRETS_DIR="$HOME/.secrets/ironhack/v2-ha-voting-app"
mkdir -p "$SECRETS_DIR"
echo "✓ Secrets directory ready: $SECRETS_DIR"

# 2. If .env doesn't exist in secrets dir, copy from env_template
if [ ! -f "$SECRETS_DIR/.env" ]; then
    if [ -f "env_template" ]; then
        cp env_template "$SECRETS_DIR/.env"
        echo "✓ Created .env from env_template in secrets directory"
    else
        echo "✗ Error: env_template not found"
        exit 1
    fi
else
    echo "✓ .env already exists in secrets directory"
fi

# 3. Remove local .env if it exists (and is not a symlink)
if [ -f .env ] && [ ! -L .env ]; then
    mv .env .env.backup
    echo "✓ Backed up existing .env to .env.backup"
fi

# 4. Create symlink if it doesn't exist
if [ ! -L .env ]; then
    ln -s "$SECRETS_DIR/.env" .env
    echo "✓ Symlink created: .env -> $SECRETS_DIR/.env"
else
    echo "✓ Symlink already exists"
fi

# 5. Verify
if [ -L .env ]; then
    echo "✓ Setup complete!"
    ls -la .env
else
    echo "✗ Setup failed"
    exit 1
fi
