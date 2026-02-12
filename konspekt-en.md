# Deployment Guide for v2-ha-voting-app Project

**Date:** February 12, 2026  
**Project:** v2-ha-voting-app - High Availability Voting Application on AWS  
**Region:** eu-central-1 (Frankfurt)

---

## Table of Contents
1. [Initial Git Setup](#1-initial-git-setup)
2. [Terraform Bootstrap - Creating S3 Backend](#2-terraform-bootstrap---creating-s3-backend)
3. [Terraform Infrastructure - Creating AWS Resources](#3-terraform-infrastructure---creating-aws-resources)
4. [Docker - Building and Publishing Images](#4-docker---building-and-publishing-images)
5. [Ansible - Deploying the Application](#5-ansible---deploying-the-application)
6. [Application Debugging](#6-application-debugging)
7. [Final Endpoints and Access](#7-final-endpoints-and-access)

---

## 1. Initial Git Setup

### Problem
```bash
error: src refspec main does not match any
```

### Solution
```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app
git init
git add .
git commit -m "Initial commit"
git branch -M main
git remote add origin <your-repo-url>
git push -u origin main
```

---

## 2. Terraform Bootstrap - Creating S3 Backend

### 2.1. Fixing Duplicate Provider Configurations

**Problem:** Provider configuration duplicated in `bootstrap/main.tf` and `bootstrap/providers.tf`

**Solution:** Removed `terraform` and `provider` blocks from `bootstrap/main.tf`, kept only in `bootstrap/providers.tf`

### 2.2. Changing Region from eu-west-3 to eu-central-1

**Reason:** VPC limit exceeded in eu-west-3 region

**Files to Update:**
- `infra/terraform/bootstrap/backend.tfvars`
- `infra/terraform/bootstrap/backend.tf`
- `infra/terraform/env/dev/backend.tf`
- `infra/terraform/env/dev/main.tf`
- `infra/terraform/env/dev/variables.tf`
- `infra/terraform/env/dev/terraform.tfvars`

**Changes in `bootstrap/backend.tfvars`:**
```hcl
region         = "eu-central-1"  # was eu-west-3
prefix         = "lwinux"
project_name   = "v2-ha-voting-app"
environment    = "dev"
aws_account_id = "686699774218"
```

### 2.3. Creating S3 Bucket for Terraform State

```bash
cd infra/terraform/bootstrap

# Temporarily disable remote backend to create bucket
mv backend.tf backend.tf.bak

# Initialize with local state
terraform init

# Create S3 bucket
terraform apply -var-file=backend.tfvars

# Output: bucket_name = "lwinux-tfstate-1631b374"

# Restore backend configuration
mv backend.tf.bak backend.tf
```

**Updated `bootstrap/backend.tf`:**
```hcl
terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"  # new bucket
    key     = "v2-ha-voting-app/bootstrap/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
}
```

**Migrate State to S3:**
```bash
terraform init -migrate-state
# Answer "yes" to migration prompt
```

---

## 3. Terraform Infrastructure - Creating AWS Resources

### 3.1. Updating Dev Environment Configuration

**Updated `env/dev/variables.tf`:**
```hcl
variable "project_name" {
  default = "v2-ha-voting-app"  # was ha-voting-app
}

variable "prefix" {
  default = "v2-lwinux-"  # was lwinux-
}

variable "aws_region" {
  default = "eu-central-1"  # was eu-west-3
}

variable "key_name" {
  default = "alex-frankfurt-key"  # was lily-terraform-feb-2026-eu-central-1
}
```

**Updated `env/dev/terraform.tfvars`:**
```hcl
project_name = "v2-ha-voting-app"
prefix       = "v2-lwinux-"

vpc = {
  name             = "v2-ha-voting-app-vpc"
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"
}

subnets = {
  public_a = {
    cidr_block  = "10.0.1.0/24"
    subnet_name = "public-a"
    az          = "eu-central-1a"  # was eu-west-3a
  }
  public_b = {
    cidr_block  = "10.0.3.0/24"
    subnet_name = "public-b"
    az          = "eu-central-1b"  # was eu-west-3b
  }
  private_a = {
    cidr_block  = "10.0.2.0/24"
    subnet_name = "private-a"
    az          = "eu-central-1a"
  }
  private_b = {
    cidr_block  = "10.0.4.0/24"
    subnet_name = "private-b"
    az          = "eu-central-1b"
  }
}

# PostgreSQL credentials
username = "postgres"
password = "postgres"
```

**Updated `env/dev/backend.tf`:**
```hcl
terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"
    key     = "v2-ha-voting-app/dev/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1.0"
    }
  }
}
```

**Added `db_name` to RDS Module (`env/dev/main.tf`):**
```hcl
module "rds" {
  source               = "../../modules/postgres"
  name                 = "${var.prefix}rds"
  db_name              = "postgres"  # ADDED
  username             = var.username
  password             = var.password
  # ...
}
```

### 3.2. Creating Infrastructure

```bash
cd infra/terraform/env/dev

# Initialize with new backend
terraform init

# Check plan
terraform plan

# Create resources (takes ~15-20 minutes)
terraform apply

# Save outputs
terraform output -json > terraform-outputs.json
```

### 3.3. Created Resources

**EC2 Instances:**
- `v2-lwinux--frontend-1`: 54.93.239.165 (public), 10.0.1.36 (private)
- `v2-lwinux--frontend-2`: 63.177.98.24 (public), 10.0.3.173 (private)
- `v2-lwinux--worker-1`: 10.0.2.35 (private only)
- `v2-lwinux--worker-2`: 10.0.4.34 (private only)

**Load Balancers:**
- ALB (Application Load Balancer): `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- NLB (Network Load Balancer): `v2-lwinux--nlb-7a906df38c5c1e0f.elb.eu-central-1.amazonaws.com`

**RDS PostgreSQL:**
- Endpoint: `v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com:5432`
- Database: `postgres`
- Username: `postgres`
- Password: `postgres`

**ElastiCache Redis:**
- Endpoint: `v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com:6379`

**SSH Key:**
- Name: `alex-frankfurt-key`
- Location: `~/.ssh/alex-frankfurt-key.pem`

---

## 4. Docker - Building and Publishing Images

### 4.1. Creating Build and Push Script

**File: `app/build-and-push.sh`**
```bash
#!/bin/bash
set -e

DOCKER_USER="u745"
VERSION="v1.0"

echo "Building Docker images..."

# Build vote app
cd vote
docker build -t ${DOCKER_USER}/vote:${VERSION} .
docker tag ${DOCKER_USER}/vote:${VERSION} ${DOCKER_USER}/vote:latest
cd ..

# Build result app
cd result
docker build -t ${DOCKER_USER}/result:${VERSION} .
docker tag ${DOCKER_USER}/result:${VERSION} ${DOCKER_USER}/result:latest
cd ..

# Build worker app
cd worker
docker build -t ${DOCKER_USER}/worker:${VERSION} .
docker tag ${DOCKER_USER}/worker:${VERSION} ${DOCKER_USER}/worker:latest
cd ..

echo "Logging in to Docker Hub..."
docker login

echo "Pushing images to Docker Hub..."
docker push ${DOCKER_USER}/vote:${VERSION}
docker push ${DOCKER_USER}/vote:latest
docker push ${DOCKER_USER}/result:${VERSION}
docker push ${DOCKER_USER}/result:latest
docker push ${DOCKER_USER}/worker:${VERSION}
docker push ${DOCKER_USER}/worker:latest

echo "Done! Images pushed to Docker Hub."
```

### 4.2. Running the Build

```bash
cd app
chmod +x build-and-push.sh
./build-and-push.sh

# Enter Docker Hub credentials when prompted
```

### 4.3. Updating docker-compose.deploy.yml

**Key Changes:**
```yaml
version: "3.8"

services:
  vote:
    image: u745/vote:latest
    environment:
      REDIS_HOST: "v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com"
      REDIS_PORT: 6379
    ports:
      - "80:80"

  result:
    image: u745/result:latest
    environment:
      # Variables for pg.Pool (used in server.js)
      PG_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PG_PORT: "5432"
      PG_USER: "postgres"
      PG_PASSWORD: "postgres"
      PG_DATABASE: "postgres"
      
      # Variables for psql CLI (additional)
      PGHOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PGPORT: "5432"
      PGUSER: "postgres"
      PGPASSWORD: 'postgres'
      PGDATABASE: "postgres"
      PGSSLMODE: "require"
      
      # Disable strict SSL certificate verification
      NODE_TLS_REJECT_UNAUTHORIZED: "0"
    ports:
      - "81:80"

  worker:
    image: u745/worker:latest
    environment:
      REDIS_HOST: "v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com"
      REDIS_PORT: 6379
      DB_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      DB_USERNAME: "postgres"
      DB_PASSWORD: "postgres"
      DB_NAME: "postgres"
      DB_SSLMODE: "Require"
      DB_SSL_TRUST: "true"
      PGSSLMODE: "require"
      PGHOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PGPORT: "5432"
      PGUSER: "postgres"
      PGPASSWORD: 'postgres'
      PGDATABASE: "postgres"
```

---

## 5. Ansible - Deploying the Application

### 5.1. Creating inventory.ini

**File: `infra/ansible/inventory.ini`**
```ini
[bastion]
v2-lwinux--frontend-1 ansible_host=54.93.239.165 ansible_user=ec2-user
v2-lwinux--frontend-2 ansible_host=63.177.98.24 ansible_user=ec2-user

[private]
v2-lwinux--worker-1 ansible_host=10.0.2.35 ansible_user=ec2-user
v2-lwinux--worker-2 ansible_host=10.0.4.34 ansible_user=ec2-user

[frontend:children]
bastion

[worker:children]
private

[all:vars]
ansible_ssh_private_key_file=~/.ssh/alex-frankfurt-key.pem
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'

[private:vars]
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165"'
```

**Important:** 
- Bastion host (frontend-1) is used as a jump host to access private instances
- ProxyCommand includes `-o StrictHostKeyChecking=no` options for automatic SSH key acceptance

### 5.2. Creating ansible.cfg

**File: `infra/ansible/ansible.cfg`**
```ini
[defaults]
inventory = inventory.ini
host_key_checking = False
timeout = 30
pipelining = True

[ssh_connection]
ssh_args = -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
```

### 5.3. Connectivity Check

```bash
cd infra/ansible

# Check all hosts availability
ansible all -m ping

# Expected result:
# v2-lwinux--frontend-1 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--frontend-2 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--worker-1 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--worker-2 | SUCCESS => { "changed": false, "ping": "pong" }
```

### 5.4. Running Playbooks

```bash
cd infra/ansible

# 1. Install base packages (Docker, Docker Compose)
ansible-playbook playbook/01_base.yml

# 2. Copy docker-compose file and start containers
ansible-playbook playbook/02_run_containers.yml

# Check container status
ansible all -m shell -a "docker ps --format 'table {{.Names}}\t{{.Status}}'"
```

### 5.5. Fixing SSH Issue to Private Hosts

**Problem:**
```
Host key verification failed
```

**Solution:** Updated `ansible_ssh_common_args` in `[private:vars]` section in `inventory.ini`, adding `-o StrictHostKeyChecking=no` to the ProxyCommand itself:

```ini
[private:vars]
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165"'
```

---

## 6. Application Debugging

### 6.1. Problem: Result App Not Connecting to PostgreSQL

**Symptoms:**
```bash
docker logs app-result
# Output: Waiting for db
```

**Network Connectivity Check:**
```bash
# Check RDS accessibility from container
ansible bastion -m shell -a "docker exec app-result nc -zv v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com 5432" -l v2-lwinux--frontend-1

# Result: Connection succeeded
```

**Check Environment Variables in Container:**
```bash
ansible bastion -m shell -a "docker exec app-result env | grep -E 'PG|PGHOST'" -l v2-lwinux--frontend-1
```

**Problem 1:** `result/server.js` uses variables `PG_HOST`, `PG_PORT`, `PG_USER`, `PG_PASSWORD`, `PG_DATABASE`, but they were not set in `docker-compose.deploy.yml`

**Solution 1:** Added variables to `docker-compose.deploy.yml`:
```yaml
result:
  environment:
    PG_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
    PG_PORT: "5432"
    PG_USER: "postgres"
    PG_PASSWORD: "postgres"
    PG_DATABASE: "postgres"
```

**Problem 2:** PostgreSQL requires SSL connection, but Node.js `pg` client was failing certificate verification

**Solution 2:** Added variable to disable strict SSL verification:
```yaml
result:
  environment:
    NODE_TLS_REJECT_UNAUTHORIZED: "0"
    PGSSLMODE: "require"
```

### 6.2. Database Connection Verification

**Install PostgreSQL Client on EC2:**
```bash
ansible bastion -b -m shell -a "yum install -y postgresql15" -l v2-lwinux--frontend-1
```

**Check Votes Table:**
```bash
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT * FROM votes;'" -l v2-lwinux--frontend-1
```

**Result:**
```
       id        | vote 
-----------------+------
 30a160c1e96755b | b
 9f1b3a033e395ba | b
(2 rows)
```

### 6.3. Container Status Check

```bash
ansible all -m shell -a "docker ps --format 'table {{.Names}}\t{{.Status}}'"

# Result:
# app-vote    | Up 2 hours (healthy)
# app-result  | Up 2 hours (healthy)
# app-worker  | Up 2 hours (healthy)
```

### 6.4. Adding Debug Logs to Result App

**Updated `result/server.js`** for debugging:
```javascript
function getVotes(client) {
  console.log("Querying votes...");
  client.query('SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote', [], function (err, result) {
    if (err) {
      console.error("Error performing query: " + err);
    } else {
      console.log("Query result:", JSON.stringify(result.rows));
      var votes = collectVotesFromResult(result);
      console.log("Collected votes:", JSON.stringify(votes));

      // Broadcast to both namespaces
      rootNamespace.emit("scores", JSON.stringify(votes));
      resultNamespace.emit("scores", JSON.stringify(votes));
      console.log("Emitted scores:", JSON.stringify(votes));
    }

    setTimeout(function () { getVotes(client); }, 1000);
  });
}
```

**Copying Updated File to Container:**
```bash
cd infra/ansible

# Copy to host
ansible bastion -m copy -a "src=../../app/result/server.js dest=/tmp/server.js" -l v2-lwinux--frontend-1

# Copy to container and restart
ansible bastion -m shell -a "docker cp /tmp/server.js app-result:/usr/local/app/server.js && docker restart app-result" -l v2-lwinux--frontend-1

# Check logs
ansible bastion -m shell -a "docker logs app-result --tail 40" -l v2-lwinux--frontend-1
```

**Log Output:**
```
Querying votes...
Query result: [{"vote":"b","count":"2"}]
Collected votes: {"a":0,"b":2}
Emitted scores: {"a":0,"b":2}
```

---

## 7. Final Endpoints and Access

### 7.1. Web Application

**Vote App (voting):**
```
http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/
```

**Result App (results):**
```
http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/result/
```

### 7.2. SSH Access

**Frontend Instances (direct access):**
```bash
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@63.177.98.24
```

**Worker Instances (via bastion):**
```bash
# Worker 1
ssh -i ~/.ssh/alex-frankfurt-key.pem -o ProxyCommand="ssh -W %h:%p -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165" ec2-user@10.0.2.35

# Worker 2
ssh -i ~/.ssh/alex-frankfurt-key.pem -o ProxyCommand="ssh -W %h:%p -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165" ec2-user@10.0.4.34
```

### 7.3. Databases

**PostgreSQL (RDS):**
```bash
psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres
# Password: postgres
```

**Redis (ElastiCache):**
```bash
redis-cli -h v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com -p 6379
```

---

## 8. Application Logic

### 8.1. Architecture

```
[User Browser] 
    ↓ HTTP
[ALB Load Balancer]
    ↓
[Vote App (Frontend-1/2)] → [Redis] ← [Worker App (Worker-1/2)] → [PostgreSQL]
    ↑                                                                      ↓
    └──────────────────────────────────────────────────────────────────────┘
[Result App (Frontend-1/2)] ← [PostgreSQL]
```

### 8.2. Components

**Vote App (Python Flask):**
- Accepts user votes
- Generates unique `voter_id` and saves in cookie
- Sends vote to Redis queue (`votes`)
- Port: 80

**Worker App (C# .NET):**
- Reads votes from Redis queue
- Creates table `votes (id VARCHAR, vote VARCHAR)`
- On first vote → `INSERT INTO votes (id, vote) VALUES (@id, @vote)`
- On repeat vote → `UPDATE votes SET vote = @vote WHERE id = @id`
- **One voter_id = one vote in database** (updated on choice change)

**Result App (Node.js + Socket.IO):**
- Queries PostgreSQL every second
- Executes `SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote`
- Sends results via WebSocket (Socket.IO) to browser
- Real-time updates without page reload
- Port: 81

### 8.3. Why It Always Shows "2 votes"

**This is correct behavior!**

The database stores **unique voters**, not click counts:

```sql
SELECT * FROM votes;

       id        | vote 
-----------------+------
 30a160c1e96755b | b    ← First voter
 9f1b3a033e395ba | b    ← Second voter
```

- If you vote again from the same browser, your vote is **updated**, not added
- `voter_id` is randomly generated and saved in browser cookie
- Each browser (device) = one unique vote
- To add more votes, need to vote from **different browsers/devices/incognito modes**

---

## 9. Useful Management Commands

### 9.1. Terraform

```bash
# View outputs
cd infra/terraform/env/dev
terraform output

# Update infrastructure
terraform apply

# Destroy resources
terraform destroy
```

### 9.2. Ansible

```bash
cd infra/ansible

# Check availability
ansible all -m ping

# Check Docker status
ansible all -m shell -a "docker ps"

# Restart containers
ansible all -m shell -a "cd /opt/app && docker-compose down && docker-compose up -d"

# View logs
ansible bastion -m shell -a "docker logs app-vote --tail 50" -l v2-lwinux--frontend-1
ansible bastion -m shell -a "docker logs app-result --tail 50" -l v2-lwinux--frontend-1
ansible worker -m shell -a "docker logs app-worker --tail 50" -l v2-lwinux--worker-1
```

### 9.3. Docker (on remote hosts)

```bash
# Connect to host
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165

# Container status
docker ps

# Logs
docker logs app-vote -f
docker logs app-result -f
docker logs app-worker -f

# Check environment variables
docker exec app-result env

# Restart
docker restart app-result

# Update images
cd /opt/app
docker-compose pull
docker-compose up -d
```

### 9.4. PostgreSQL Database

```bash
# Connect to RDS
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT * FROM votes;'" -l v2-lwinux--frontend-1

# Count votes by category
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote;'" -l v2-lwinux--frontend-1

# Clear table (for testing)
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'TRUNCATE TABLE votes;'" -l v2-lwinux--frontend-1
```

---

## 10. Troubleshooting

### 10.1. Container Won't Start

```bash
# Check logs
docker logs <container_name>

# Check environment variables
docker exec <container_name> env

# Check network connectivity
docker exec <container_name> nc -zv <host> <port>
```

### 10.2. Result App Not Updating

1. Check PostgreSQL connection:
```bash
docker exec app-result env | grep PG
```

2. Check result app logs:
```bash
docker logs app-result --tail 50
```

3. Refresh page in browser (Ctrl+F5 or incognito mode)

4. Check ALB settings for WebSocket support:
   - Target group should support sticky sessions
   - Health check should be on `/` for result app

### 10.3. Worker Not Processing Votes

```bash
# Check Redis connection
docker exec app-worker nc -zv <redis-endpoint> 6379

# Check PostgreSQL connection
docker exec app-worker nc -zv <rds-endpoint> 5432

# Check logs
docker logs app-worker --tail 100
```

### 10.4. Ansible Can't Connect to Private Hosts

Ensure that:
1. SSH key exists: `ls -la ~/.ssh/alex-frankfurt-key.pem`
2. Key permissions: `chmod 400 ~/.ssh/alex-frankfurt-key.pem`
3. Bastion host is accessible: `ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165`
4. In `inventory.ini`, ProxyCommand is properly configured with `-o StrictHostKeyChecking=no`

---

## 11. Main Problems and Solutions

| Problem | Cause | Solution |
|---------|-------|----------|
| `error: src refspec main does not match any` | No commits in repository | `git init && git add . && git commit` |
| `Duplicate provider configuration` | Provider duplication in `main.tf` and `providers.tf` | Remove from `main.tf`, keep only in `providers.tf` |
| `VpcLimitExceeded` | VPC limit exceeded in eu-west-3 | Change region to eu-central-1 |
| `InvalidKeyPair.NotFound` | Wrong SSH key | Update `key_name` to `alex-frankfurt-key` |
| `14 to destroy` in terraform plan | Wrong state (from old project) | Update backend.tf with new state key |
| Ansible can't connect to private hosts | Host key verification failed | Add `-o StrictHostKeyChecking=no` to ProxyCommand |
| Result app: "Waiting for db" | Missing `PG_HOST`, `PG_USER` variables | Add variables to docker-compose.deploy.yml |
| Result app: connection timeout | PostgreSQL SSL certificate failing verification | Add `NODE_TLS_REJECT_UNAUTHORIZED: "0"` |
| Always shows "2 votes" | Correct behavior - one browser = one vote | Vote from different browsers/devices |

---

## 12. Next Steps (Optional)

1. **Configure SSL for ALB:**
   - Get certificate in AWS Certificate Manager
   - Add HTTPS listener to ALB
   - Configure redirect from HTTP to HTTPS

2. **Set Up Monitoring:**
   - CloudWatch Logs for containers
   - CloudWatch Alarms for health checks
   - CloudWatch Dashboards for metrics

3. **Configure CI/CD:**
   - GitHub Actions for automatic image builds
   - Automatic deployment on push to main

4. **Improve Security:**
   - Use AWS Secrets Manager for passwords
   - Restrict Security Groups by IP
   - Enable RDS and ElastiCache encryption

5. **Configure Auto-scaling:**
   - Auto Scaling Group for frontend instances
   - Target tracking policy by CPU/Memory

---

## Resources

- **Docker Hub:** https://hub.docker.com/u/u745
- **Terraform State:** s3://lwinux-tfstate-1631b374/v2-ha-voting-app/
- **AWS Region:** eu-central-1 (Frankfurt)
- **SSH Key:** alex-frankfurt-key

---

**End of Guide**
