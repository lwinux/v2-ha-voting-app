output "nat_gw_id" {
  value = aws_nat_gateway.main.id
}
output "nat_gw_name" {
  value = aws_nat_gateway.main.tags["Name"]
}