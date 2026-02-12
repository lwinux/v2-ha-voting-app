locals {
  common_tags = {
    Project   = var.project_name
    ManagedBy = "terraform"
  }

  additional_ssh_keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEN11LBZp4SNdxWiOqQLyxVi2tunely2kKmVfOOZzGGz vmadmin@vm2",
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEkzk7DrGS6MIHy3H9pNfm1yHBWpRsE3XT+HMFLUlP1u mr.pip@MacBookAir",
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDXvKFYoAByU5q6nRvxSYxCY55hxYq1UmlnEWaa7O/KkDfYY3eLuZu/IEFeQ/h1eOQVQMHg/XRecKvAijlrGwPJnh6D43jJ/R+lZK7AFwiI33df9UGFigVuTJ+HB/yhJp9KuRdT3+g+EpbvFpXNrNfCSfJBoV+0J/cwf3XCvUqNGXOSILYOHqRMNrGk6BVB//U6ZBkepuea0/rxTBhgL+XFq3QnpLTZ4IedkSvgrvRQcKjNoIntScp62UkP+U1ijodxVZI0ZE7m3JPaOshWK/y2cyi18Z6JeueNS1psJ+7aSp4qUWMXCWfU4piE4aRP48NupeTXSjSlvXkHyCSPVrFp alex-frankfurt-key"
  ]

  user_data_script = <<-EOF
    #!/bin/bash
    %{for key in local.additional_ssh_keys~}
    echo "${key}" >> /home/ec2-user/.ssh/authorized_keys
    %{endfor~}
  EOF
}


provider "aws" {
  region = "eu-central-1"
}

################################################################################
# VPC and Networking
################################################################################

module "aws_vpc" {
  source           = "../../modules/network/vpc"
  vpc_name         = var.vpc.name
  instance_tenancy = var.vpc.instance_tenancy
  cidr_block       = var.vpc.cidr_block
}

module "aws_subnet" {
  source   = "../../modules/network/subnet"
  for_each = var.subnets

  vpc_id      = module.aws_vpc.vpc_id
  cidr_block  = each.value.cidr_block
  subnet_name = "ha-sub-${each.value.subnet_name}"
  az          = each.value.az
  depends_on  = [module.aws_vpc]
}

module "aws_internet_gateway" {
  source   = "../../modules/network/internet-gateway"
  vpc_id   = module.aws_vpc.vpc_id
  igw_name = var.igw
}
# Public RT -> IGW
module "public_rt" {
  source     = "../../modules/network/routetable"
  vpc_id     = module.aws_vpc.vpc_id
  type       = "public"
  igw_id     = module.aws_internet_gateway.igw_id
  rt_name    = "${var.prefix}-igw-public-rt"
  cidr_block = "0.0.0.0/0"
}

module "nat_gateway" {
  source = "../../modules/network/nat-gateway"
  for_each = {
    public_a = module.aws_subnet["public_a"].subnet_id
    public_b = module.aws_subnet["public_b"].subnet_id
  }
  subnet_id   = each.value
  nat_gw_name = "${var.prefix}-${each.key}-nat-gateway"
}
# Private RTs -> NAT (one per AZ/NAT)
module "private_rt" {
  for_each = module.nat_gateway

  source         = "../../modules/network/routetable"
  vpc_id         = module.aws_vpc.vpc_id
  type           = "private"
  nat_gateway_id = each.value.nat_gw_id
  rt_name        = "${var.prefix}-${each.key}-private-rt"
  cidr_block     = "0.0.0.0/0"
}


# Associate public subnets to public RT
resource "aws_route_table_association" "public" {
  for_each = {
    public_a = module.aws_subnet["public_a"].subnet_id
    public_b = module.aws_subnet["public_b"].subnet_id
  }

  subnet_id      = each.value
  route_table_id = module.public_rt.rt-id
}

# Associate private subnets to matching private RT
resource "aws_route_table_association" "private" {
  for_each = {
    private_a = "public_a"
    private_b = "public_b"
  }

  subnet_id      = module.aws_subnet[each.key].subnet_id
  route_table_id = module.private_rt[each.value].rt-id
}

################################################################################
# EC2 Compute Instances
################################################################################

module "compute" {
  source = "../../modules/compute"
  instances = [
    {
      name                        = "${var.prefix}-frontend-1"
      subnet_id                   = module.aws_subnet["public_a"].subnet_id
      associate_public_ip_address = true
      security_group_ids          = [aws_security_group.frontend.id]
    },
    {
      name                        = "${var.prefix}-frontend-2"
      subnet_id                   = module.aws_subnet["public_b"].subnet_id
      associate_public_ip_address = true
      security_group_ids          = [aws_security_group.frontend.id]
    },
    {
      name                        = "${var.prefix}-worker-1"
      subnet_id                   = module.aws_subnet["private_a"].subnet_id
      associate_public_ip_address = false
      security_group_ids          = [aws_security_group.backend.id]
    },
    {
      name                        = "${var.prefix}-worker-2"
      subnet_id                   = module.aws_subnet["private_b"].subnet_id
      associate_public_ip_address = false
      security_group_ids          = [aws_security_group.backend.id]
    }
  ]
  key_name  = var.key_name
  user_data = local.user_data_script
}

################################################################################
# Application Load Balancer (ALB) - Public
################################################################################

# ALB in public_a + public_b
resource "aws_lb" "alb" {
  name               = "${var.prefix}-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [aws_security_group.alb_sg.id]

  subnets = [
    module.aws_subnet["public_a"].subnet_id,
    module.aws_subnet["public_b"].subnet_id
  ]

  enable_deletion_protection = false

  tags = {
    Name = "${var.prefix}-alb"
  }
}

# Vote Target Group (port 8080)
resource "aws_lb_target_group" "vote_tg" {
  name        = "${var.prefix}-vote-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = module.aws_vpc.vpc_id
  target_type = "instance"

  health_check {
    protocol            = "HTTP"
    path                = "/"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  tags = {
    Name = "${var.prefix}-vote-tg"
  }
}

# Result Target Group (port 8081)
resource "aws_lb_target_group" "result_tg" {
  name        = "${var.prefix}-result-tg"
  port        = 8081
  protocol    = "HTTP"
  vpc_id      = module.aws_vpc.vpc_id
  target_type = "instance"

  health_check {
    protocol            = "HTTP"
    path                = "/"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }

  tags = {
    Name = "${var.prefix}-result-tg"
  }
}

# DNS Module - Creates Route53 records and ACM certificate
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M" # Specific zone ID (multiple zones with same name exist)
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}

# HTTPS Listener for ALB (port 443)
resource "aws_lb_listener" "alb_https" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"
  certificate_arn   = module.dns.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vote_tg.arn
  }
}

# HTTP to HTTPS Redirect Listener (port 80)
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

# Listener Rule for /result path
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

# Listener Rule for Ironhack voting app path with host header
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

# Attach frontend instances to Vote Target Group (port 8080)
resource "aws_lb_target_group_attachment" "vote" {
  for_each = {
    for name, id in module.compute.instance_ids :
    name => id if can(regex("frontend", name))
  }

  target_group_arn = aws_lb_target_group.vote_tg.arn
  target_id        = each.value
  port             = 8080
}

# Attach frontend instances to Result Target Group (port 8081)
resource "aws_lb_target_group_attachment" "result" {
  for_each = {
    for name, id in module.compute.instance_ids :
    name => id if can(regex("frontend", name))
  }

  target_group_arn = aws_lb_target_group.result_tg.arn
  target_id        = each.value
  port             = 8081
}

################################################################################
# Network Load Balancer (NLB) - Internal
################################################################################

resource "aws_lb" "nlb" {
  name               = "${var.prefix}-nlb"
  internal           = true
  load_balancer_type = "network"

  subnets = [
    module.aws_subnet["private_a"].subnet_id,
    module.aws_subnet["private_b"].subnet_id
  ]

  tags = {
    Name = "${var.prefix}-nlb"
  }
}

# NLB Target Group for backend instances
resource "aws_lb_target_group" "backend_tg" {
  name        = "${var.prefix}-backend-tg"
  port        = 8080
  protocol    = "TCP"
  vpc_id      = module.aws_vpc.vpc_id
  target_type = "instance"
}
# NLB Listener for TCP on port 8080
resource "aws_lb_listener" "nlb_listener" {
  load_balancer_arn = aws_lb.nlb.arn
  port              = 8080
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend_tg.arn
  }
}

# Attach only worker instances (filtered by "worker" in name)
resource "aws_lb_target_group_attachment" "workers" {
  for_each = {
    for name, id in module.compute.instance_ids :
    name => id if can(regex("worker", name))
  }

  target_group_arn = aws_lb_target_group.backend_tg.arn
  target_id        = each.value
  port             = 8080
}

################################################################################
# Data Layer - Redis and PostgreSQL
################################################################################

module "redis" {
  source       = "../../modules/redis"
  prefix       = var.prefix
  project_name = var.project_name
  environment  = var.environment
  vpc_id       = module.aws_vpc.vpc_id
  private_subnet_ids = [
    module.aws_subnet["private_a"].subnet_id,
    module.aws_subnet["private_b"].subnet_id
  ]
  ec2_security_group_ids = [
    aws_security_group.frontend.id,
    aws_security_group.backend.id
  ]

  tags = local.common_tags

  depends_on = [
    module.aws_subnet,
    aws_security_group.frontend,
    aws_security_group.backend
  ]
}

module "rds" {
  source               = "../../modules/postgres"
  name                 = "${var.prefix}rds"
  db_name              = "postgres"
  username             = var.username
  password             = var.password
  private_subnet_ids   = [for k, v in module.aws_subnet : v.subnet_id if startswith(k, "private_")]
  security_group_ids   = [aws_security_group.postgres.id]
  db_subnet_group_name = module.aws_subnet["private_a"].subnet_id
}
