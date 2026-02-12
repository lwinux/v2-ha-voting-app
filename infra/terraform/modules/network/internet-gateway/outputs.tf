output "igw_id" {
  value = aws_internet_gateway.gw.id
}
output "igwname" {
  value = aws_internet_gateway.gw.tags["Name"]
}