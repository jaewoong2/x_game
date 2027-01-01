terraform {
  backend "s3" {
    profile      = "woongs_full"
    region       = "ap-northeast-2"
    key          = "studio/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
