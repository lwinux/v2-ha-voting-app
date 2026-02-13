# v2-ha-voting-app - High Availability Voting Application

## Project Overview
Multi-stack DevOps infrastructure automation project deploying a highly available voting application on AWS using Terraform, Ansible, Docker, and Docker Compose.

**Region:** eu-central-1 (Frankfurt)  
**Date:** February 12, 2026

---

## Objectives
- Deploy multi-tier voting application with high availability architecture
- Automate infrastructure provisioning using Terraform
- Automate application deployment using Ansible
- Implement load balancing across multiple availability zones
- Integrate managed services (RDS PostgreSQL, ElastiCache Redis)
- Configure networking with public/private subnets and bastion access

---

## Architecture

![High Availability Architecture](docs/images/architecture-v2-ha.png)

### Application Flow
```
[Users] → [DNS/Route53] → [ALB/HTTPS] → [Vote/Result Apps (AZ-A + AZ-B)]
                                                      ↓
                          [Worker Apps (Private AZ-A + AZ-B)] 
                                                      ↓
                          [RDS PostgreSQL (Multi-AZ)] + [ElastiCache Redis]
```

### Infrastructure Components
- **EC2 Instances:** 4 instances (2 frontend in public subnets, 2 workers in private subnets)
- **Load Balancers:** ALB for HTTP traffic, NLB for TCP traffic
- **Database:** RDS PostgreSQL (Multi-AZ capable)
- **Cache:** ElastiCache Redis cluster
- **Networking:** VPC with 2 public and 2 private subnets across 2 availability zones

### Application Stack
- **Vote App:** Python Flask application (port 80)
- **Result App:** Node.js + Socket.IO for real-time results (port 81)
- **Worker App:** C# .NET for processing votes from Redis to PostgreSQL

---

## What Was Done

### 1. Infrastructure Automation (Terraform)
- Created S3 backend for remote state management
- Provisioned VPC with public/private subnet architecture across 2 AZs
- Deployed 4 EC2 instances (2 frontend, 2 backend)
- Configured Application Load Balancer and Network Load Balancer
- Set up RDS PostgreSQL database with security groups
- Created ElastiCache Redis cluster
- Configured security groups and IAM roles

### 2. Application Containerization (Docker)
- Built Docker images for vote, result, and worker applications
- Published images to Docker Hub (u745/vote, u745/result, u745/worker)
- Created docker-compose.deploy.yml with environment-specific configurations

### 3. Configuration Management (Ansible)
- Created inventory with bastion host for private instance access
- Automated Docker and Docker Compose installation
- Deployed applications using docker-compose on all instances
- Configured SSH proxy through bastion host for private instances

### 4. Application Deployment
- Deployed vote app on frontend instances
- Deployed result app on frontend instances
- Deployed worker app on backend instances
- Configured load balancer routing and health checks

### 5. DNS and HTTPS Configuration (Terraform)
- Created DNS module for Route53 record management
- Integrated AWS Certificate Manager (ACM) for SSL/TLS certificates
- Configured HTTPS listener on ALB with automatic certificate validation
- Set up HTTP to HTTPS redirect (301)
- Configured custom domain with DNS CNAME records

---

## Key Challenges and Solutions

### 1. Git Repository Setup
**Problem:** `error: src refspec main does not match any`  
**Solution:** Initialized repository with initial commit before pushing to remote

### 2. Terraform Provider Configuration
**Problem:** Duplicate provider configuration in multiple files  
**Solution:** Consolidated provider blocks in providers.tf only, removed from main.tf

### 3. AWS Region VPC Limits
**Problem:** VPC limit exceeded in eu-west-3 region  
**Solution:** Migrated entire infrastructure to eu-central-1 (Frankfurt) region

### 4. Terraform State Management
**Problem:** Creating S3 backend for state storage (chicken-egg problem)  
**Solution:** 
- Temporarily disabled backend configuration
- Created S3 bucket with local state
- Re-enabled backend and migrated state to S3

### 5. SSH Access to Private Instances
**Problem:** Ansible couldn't connect to worker instances in private subnets  
**Solution:** 
- Configured bastion host (frontend-1) as jump host
- Added ProxyCommand with StrictHostKeyChecking=no in inventory.ini
- Configured ansible.cfg with proper SSH settings

### 6. PostgreSQL SSL Connection Issues
**Problem:** Result app stuck on "Waiting for db", couldn't connect to RDS  
**Root Causes:**
- Missing environment variables (PG_HOST, PG_USER, PG_PASSWORD)
- SSL certificate verification failure

**Solutions:**
- Added all required PG_* environment variables to docker-compose.deploy.yml
- Disabled strict SSL verification: `NODE_TLS_REJECT_UNAUTHORIZED: "0"`
- Set `PGSSLMODE: "require"` for secure connections

### 7. Worker App Database Configuration
**Problem:** Worker couldn't connect to PostgreSQL with SSL  
**Solution:** Added DB_SSLMODE and DB_SSL_TRUST environment variables for .NET worker

---

## Deployment Results

### Live Endpoints
- **Vote App:** http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/
- **Result App:** http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/result/

### Infrastructure
- **Frontend Instances:** 2 EC2 instances in public subnets (eu-central-1a, eu-central-1b)
- **Worker Instances:** 2 EC2 instances in private subnets (eu-central-1a, eu-central-1b)
- **RDS Endpoint:** v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com
- **Redis Endpoint:** v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com

### Application Behavior
- Real-time vote counting with WebSocket updates
- One vote per browser/device (cookie-based voter_id)
- Votes stored in PostgreSQL, cached in Redis
- Worker processes votes asynchronously from Redis queue

---

## Technologies Used
- **IaC:** Terraform
- **Configuration Management:** Ansible
- **Containers:** Docker, Docker Compose
- **Cloud Provider:** AWS (EC2, RDS, ElastiCache, ALB, NLB, VPC)
- **Programming Languages:** Python (Flask), Node.js, C# (.NET)
- **Databases:** PostgreSQL (RDS), Redis (ElastiCache)
- **Version Control:** Git, GitHub

---

## Quick Start

### Prerequisites
- AWS account with appropriate permissions
- Terraform >= 1.0
- Ansible >= 2.9
- Docker and Docker Compose
- SSH key pair in AWS

### Deployment Steps
1. **Bootstrap Terraform Backend:**
   ```bash
   cd infra/terraform/bootstrap
   terraform init && terraform apply
   ```

2. **Provision Infrastructure:**
   ```bash
   cd ../env/dev
   terraform init && terraform apply
   ```

3. **Build and Push Docker Images:**
   ```bash
   cd ../../../../app
   ./build-and-push.sh
   ```

4. **Deploy Application:**
   ```bash
   cd ../infra/ansible
   ansible-playbook playbook/01_base.yml
   ansible-playbook playbook/02_run_containers.yml
   ```

---

## Project Structure
```
v2-ha-voting-app/
├── app/
│   ├── vote/              # Python Flask voting app
│   ├── result/            # Node.js result display app
│   ├── worker/            # .NET worker for vote processing
│   └── docker-compose.deploy.yml
├── infra/
│   ├── terraform/
│   │   ├── bootstrap/     # S3 backend setup
│   │   ├── env/dev/       # Dev environment infrastructure
│   │   └── modules/       # Reusable Terraform modules
│   └── ansible/
│       ├── playbook/      # Ansible playbooks
│       └── inventory.ini  # Inventory with bastion config
└── docs/                  # Additional documentation
```

---

## Lessons Learned
1. **Remote State is Critical:** Always set up Terraform backend before creating resources
2. **Bastion Hosts:** Essential for secure access to private subnets
3. **SSL/TLS Configuration:** Managed databases require careful SSL configuration
4. **Environment Variables:** Critical for application configuration in containers
5. **Region Planning:** Check service limits before selecting AWS region
6. **Automation First:** Ansible saves time for multi-instance deployments

---

## Future Improvements
- Implement Auto Scaling Groups for dynamic scaling
- Set up CloudWatch monitoring and alarms
- Implement CI/CD pipeline with GitHub Actions
- Use AWS Secrets Manager for sensitive data
- Add backup and disaster recovery procedures

---

## Documentation
- Detailed deployment guide: `konspekt-en.md`
- Docker build instructions: `app/DOCKER_BUILD.md`
- Ansible configuration: `infra/ansible/README.md`

---

## Author
Project completed as part of IronHack DevOps Infrastructure Automation curriculum.

**Status:** ✅ Successfully deployed and operational
