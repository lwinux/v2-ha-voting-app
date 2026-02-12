output "rt-id" {
  value = aws_route_table.main.id
}
output "rt-name" {
  value = aws_route_table.main.tags["Name"]
}   