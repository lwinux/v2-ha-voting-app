locals {
  zone = trim(var.zone_name, ".")
}

resource "aws_route53_zone" "private" {
  name = local.zone

  vpc {
    vpc_id = var.vpc_id
  }

  comment = "Private hosted zone for internal load balancer DNS"
}

resource "aws_route53_record" "alb_alias" {
  for_each = var.alb == null ? toset([]) : var.alb.records

  zone_id = aws_route53_zone.private.zone_id
  name    = "${each.value}.${local.zone}"
  type    = "A"

  alias {
    name                   = var.alb.dns_name
    zone_id                = var.alb.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "nlb_alias" {
  for_each = var.nlb == null ? toset([]) : var.nlb.records

  zone_id = aws_route53_zone.private.zone_id
  name    = "${each.value}.${local.zone}"
  type    = "A"

  alias {
    name                   = var.nlb.dns_name
    zone_id                = var.nlb.zone_id
    evaluate_target_health = true
  }
}
