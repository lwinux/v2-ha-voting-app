

terraform {
  backend "s3" {
    bucket         = "lwinux-tfstate-7546f528"  
    key            = "ha-voting-app/bootstrap/terraform.tfstate"
    region         = "eu-west-3"
    encrypt        = true
  }
}

