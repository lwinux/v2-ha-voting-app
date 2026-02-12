# Environment Setup Guide

## Quick Setup: .env Configuration

### Option 1: Manual Setup (Quick)
```bash
# Create secrets directory
mkdir -p ~/.secrets/ironhack/ha-voting-app

# Copy template to secrets location
cp env_template ~/.secrets/ironhack/ha-voting-app/.env

# Create symlink in project
ln -s ~/.secrets/ironhack/ha-voting-app/.env .env

# Verify symlink
ls -la .env
```

### Option 2: Using Script (Recommended)
```bash
# Make script executable
chmod +x env_script.sh

# Run setup script
./env_script.sh
```

## What Happens:
1. **Creates directory** `~/.secrets/ironhack/ha-voting-app/`
2. **Copies** `env_template` → `~/.secrets/ironhack/ha-voting-app/.env`
3. **Creates symlink** `.env` → `~/.secrets/ironhack/ha-voting-app/.env`

## After Setup:
```bash
# Edit actual secret values
nano ~/.secrets/ironhack/ha-voting-app/.env

# Or edit via symlink (same thing)
nano .env
```

## Benefits:
- ✅ `.env` available across all git branches
- ✅ Secrets stored outside repository
- ✅ `.env` in `.gitignore` (won't be committed)
- ✅ Single source of truth for environment variables

## Verification:
```bash
# Check if symlink exists
ls -la .env

# Should output something like:
# lrwxrwxrwx 1 user user 45 Feb 10 ... .env -> /home/user/.secrets/ironhack/ha-voting-app/.env

# Check if .env is ignored by git
git status
```

## Notes:
- The symlink persists across git branch switches
- Edit values in `~/.secrets/ironhack/ha-voting-app/.env`
- Keep `env_template` as documentation for required variables
