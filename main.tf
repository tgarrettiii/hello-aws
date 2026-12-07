terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "tfstate-596144666371-596144666371-us-west-2-an"
    key          = "hello-aws/terraform.tfstate"
    region       = "us-west-2"
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-west-2"
}

module "hello_service" {
    source     = "github.com/tgarrettiii/github-workflows//terraform-modules/lambda-api?ref=main"
  service_name = "hello-aws-java"
  runtime      = "java21"
  route_key    = "GET /hello"
}

output "hello_endpoint" {
  value = "${module.hello_service.api_endpoint}/hello"
}
