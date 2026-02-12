locals {
  instances_by_name = {
    for inst in var.instances : inst.name => inst
  }
}

module "ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"

  for_each = local.instances_by_name

  name = "instance-${each.key}"

  instance_type = var.instance_type
  key_name      = var.key_name
  user_data     = var.user_data
  monitoring    = true #?
  subnet_id     = each.value.subnet_id

  associate_public_ip_address = each.value.associate_public_ip_address

  create_security_group  = false
  vpc_security_group_ids = each.value.security_group_ids
  
  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}