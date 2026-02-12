output "subnet_id" {
  value = aws_subnet.main.id
}
output "subnet_name" {
  value = aws_subnet.main.tags["Name"]
}
output "subnet_cidr" {
  value = aws_subnet.main.cidr_block
}

