variable "aws_region" {
  default = "eu-central-1"
}

output "server_public_ip" {
  value = aws_eip.server.public_ip
}

output "frontend_website_url" {
  description = "S3 static website endpoint"
  value       = aws_s3_bucket_website_configuration.frontend.website_endpoint
}

output "backend_public_ip_elastic_ip" {
  description = "Elastic IP of the backend"
  value       = aws_eip.server.public_ip
}
