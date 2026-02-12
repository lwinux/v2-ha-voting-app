output "vpc_id" {
  value = aws_vpc.main.id
}
output "vpc_name" {
  value = aws_vpc.main.tags["Name"]
}
output "VPC_CIDR" {
  value = aws_vpc.main.cidr_block
}