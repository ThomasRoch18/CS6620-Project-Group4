terraform {
  backend "s3" {
    bucket       = "ush-tfstate-780478884256"
    key          = "cs6620/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
