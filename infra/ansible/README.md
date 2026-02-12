# Ansible Deployment - v2-ha-voting-app

## Infrastructure Details

**Region:** eu-central-1  
**Project:** v2-ha-voting-app

### Endpoints

- **ALB (Frontend):** `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- **NLB (Backend):** `v2-lwinux--nlb-a2bfaec73c3971ce.elb.eu-central-1.amazonaws.com`
- **PostgreSQL RDS:** `v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com:5432`
- **Redis ElastiCache:** `v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com:6379`

### Instances

**Frontend (Bastion):**
- `v2-lwinux--frontend-1`: 54.93.239.165
- `v2-lwinux--frontend-2`: 63.177.98.24

**Workers (Private):**
- `v2-lwinux--worker-1`: 10.0.2.35
- `v2-lwinux--worker-2`: 10.0.4.34

## Quick Start

```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/infra/ansible

# Test connectivity
ansible all -m ping

# Run base setup (Docker installation)
ansible-playbook playbook/01_base.yml

# Deploy containers
ansible-playbook playbook/02_run_containers.yml
```

## SSH Access

**Frontend instances (direct):**
```bash
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@63.177.98.24
```

**Worker instances (via bastion):**
```bash
ssh -i ~/.ssh/alex-frankfurt-key.pem -J ec2-user@54.93.239.165 ec2-user@10.0.2.35
ssh -i ~/.ssh/alex-frankfurt-key.pem -J ec2-user@54.93.239.165 ec2-user@10.0.4.34
```

## Application Access

**Vote App:** `http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com:8080`  
**Result App:** `http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com:8081`
