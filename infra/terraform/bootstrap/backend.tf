

terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"
    key     = "v2-ha-voting-app/bootstrap/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
}

