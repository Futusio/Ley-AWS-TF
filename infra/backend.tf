terraform {
  backend "s3" {
    bucket       = "ley-tf-state-27857"
    key          = "ley-lab/terraform.tfstate"
    region       = "eu-north-1"
    use_lockfile = true # native S3 locking, no DynamoDB table
  }
}
