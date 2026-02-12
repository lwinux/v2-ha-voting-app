terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"
    key     = "v2-ha-voting-app/dev/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1.0"
    }
  }
}