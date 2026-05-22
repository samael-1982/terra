 terraform {
    backend "s3" {
      bucket       = "nikita-terraform-state-dev"
      key          = "react-app/dev/terraform.tfstate"
      region       = "eu-central-1"
      use_lockfile = true
    }
  }
