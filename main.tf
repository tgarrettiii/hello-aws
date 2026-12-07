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

locals {
  lambda_service = join(".", ["lambda", "amazonaws", "com"])
  apigw_service  = join(".", ["apigateway", "amazonaws", "com"])
}

# 1. IAM Role allowing Lambda to execute and write CloudWatch logs
resource "aws_iam_role" "lambda_role" {
  name = "hello-aws-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = local.lambda_service
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logs" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# 2. The Java Lambda Function
resource "aws_lambda_function" "hello_lambda" {
  function_name    = "hello-aws-java"
  runtime          = "java21"
  handler          = "io.quarkus.amazon.lambda.runtime.QuarkusStreamHandler::handleRequest"
  filename         = "${path.module}/target/function.zip"
  source_code_hash = filebase64sha256("${path.module}/target/function.zip")
  memory_size      = 512
  timeout          = 15
  role             = aws_iam_role.lambda_role.arn
}

# 3. API Gateway (HTTP API)
resource "aws_apigatewayv2_api" "http_api" {
  name          = "hello-aws-gateway"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id                 = aws_apigatewayv2_api.http_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.hello_lambda.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "hello_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "GET /hello"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.http_api.id
  name        = "$default"
  auto_deploy = true
}

# 4. Permission allowing API Gateway to invoke the Lambda
resource "aws_lambda_permission" "apigw_permission" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.hello_lambda.function_name
  principal     = local.apigw_service
  source_arn    = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

# 5. Output the live endpoint URL
output "hello_endpoint" {
  value = "${aws_apigatewayv2_api.http_api.api_endpoint}/hello"
}
