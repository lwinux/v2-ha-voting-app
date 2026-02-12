

resource "aws_security_group" "frontend" {
  name        = "${var.project_name}-dev-frontend-sg"
  description = "Frontend SG (public HTTP)"
  vpc_id      = module.aws_vpc.vpc_id

  tags = {
    Name        = "${var.project_name}-dev-frontend-sg"
    Environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "frontend_ssh" {
  security_group_id = aws_security_group.frontend.id
  description       = "Allow SSH to bastion from my IP"
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  cidr_ipv4         = var.my_ip_cidr
}

resource "aws_vpc_security_group_ingress_rule" "frontend_http" {
  security_group_id = aws_security_group.frontend.id
  description       = "Allow HTTP from internet"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "frontend_https" {
  security_group_id = aws_security_group.frontend.id
  description       = "Allow HTTPS from internet"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "frontend_all" {
  security_group_id = aws_security_group.frontend.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_security_group" "backend" {
  name        = "${var.project_name}-dev-backend-sg"
  description = "Backend SG (private)"
  vpc_id      = module.aws_vpc.vpc_id

  tags = {
    Name        = "${var.project_name}-dev-backend-sg"
    Environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "backend_ssh_from_bastion" {
  security_group_id            = aws_security_group.backend.id
  description                  = "Allow SSH from bastion (frontend SG)"
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.frontend.id
}
# needs to be removed after ALB SG is added
# but keeping for now to allow SSH access to backend instances during setup
resource "aws_vpc_security_group_ingress_rule" "backend_from_frontend" {
  security_group_id            = aws_security_group.backend.id
  description                  = "Allow backend port from frontend SG"
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.frontend.id
}

resource "aws_vpc_security_group_egress_rule" "backend_all" {
  security_group_id = aws_security_group.backend.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

########################################
# - Added dedicated ALB Security Group (alb_sg) with HTTP/HTTPS from internet
# - Added backend rule to allow 8080 from ALB SG
########################################

resource "aws_security_group" "alb_sg" {
  name        = "${var.project_name}-dev-alb-sg"
  description = "ALB SG (public HTTP/HTTPS)"
  vpc_id      = module.aws_vpc.vpc_id

  tags = {
    Name = "${var.project_name}-dev-alb-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb_sg.id
  description       = "Allow HTTP from internet"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.alb_sg.id
  description       = "Allow HTTPS from internet"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_all_out" {
  security_group_id = aws_security_group.alb_sg.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}


resource "aws_security_group" "postgres" {
  name        = "${var.project_name}-postgres-sg"
  description = "Postgres access"
  vpc_id      = module.aws_vpc.vpc_id

  tags = {
    Name        = "${var.project_name}-postgres-sg"
    Environment = "dev"
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_backend" {
  security_group_id            = aws_security_group.postgres.id
  description                  = "Postgres from backend SG"
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.backend.id
}
resource "aws_vpc_security_group_ingress_rule" "postgres_from_frontend" {
  security_group_id            = aws_security_group.postgres.id
  description                  = "Postgres from frontend SG"
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.frontend.id
}

resource "aws_vpc_security_group_egress_rule" "postgres_all" {
  security_group_id = aws_security_group.postgres.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# Network Load Balancer 
resource "aws_vpc_security_group_ingress_rule" "backend_from_nlb" {
  security_group_id = aws_security_group.backend.id
  from_port         = 8080
  to_port           = 8080
  ip_protocol       = "tcp"
  cidr_ipv4         = var.vpc.cidr_block
}

#added rules for vote and result apps from ALB
resource "aws_vpc_security_group_ingress_rule" "frontend_vote_from_alb" {
  security_group_id            = aws_security_group.frontend.id
  description                  = "Allow vote app (8080) from ALB"
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.alb_sg.id
}

resource "aws_vpc_security_group_ingress_rule" "frontend_result_from_alb" {
  security_group_id            = aws_security_group.frontend.id
  description                  = "Allow result app (8081) from ALB"
  from_port                    = 8081
  to_port                      = 8081
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.alb_sg.id
}