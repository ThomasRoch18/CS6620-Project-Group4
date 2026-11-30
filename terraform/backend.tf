terraform {
  backend "s3" {
    bucket       = "tf-bucket-state-v1"
    key          = "cs6620/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
