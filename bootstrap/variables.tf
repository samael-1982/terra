variable "region" {
  description = "AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "bucket_name" {
  description = "S3 bucket for terraform state"
  type        = string
  default     = "nikita-tf-state-dev"
}

variable "dynamodb_table" {
  description = "DynamoDB table for locking"
  type        = string
  default     = "terraform-locks"
}