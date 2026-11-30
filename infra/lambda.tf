resource "aws_cloudwatch_log_group" "consumer" {
  name              = "/aws/lambda/chunk-consumer-tf"
  retention_in_days = 7 # default is "never expire"
}

data "archive_file" "consumer" {
  type        = "zip"
  source_file = "${path.module}/../src/handler.py" # application code lives outside infra/
  output_path = "${path.module}/build/handler.zip"
}

resource "aws_lambda_function" "consumer" {
  function_name    = "chunk-consumer-tf"
  role             = aws_iam_role.consumer.arn
  runtime          = "python3.13"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.consumer.output_path
  source_code_hash = data.archive_file.consumer.output_base64sha256
  timeout          = 10

  depends_on = [aws_cloudwatch_log_group.consumer]
}

resource "aws_lambda_event_source_mapping" "consumer" {
  event_source_arn                   = aws_sqs_queue.main.arn
  function_name                      = aws_lambda_function.consumer.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  function_response_types            = ["ReportBatchItemFailures"]

  # create the mapping only after the role can read the queue
  depends_on = [aws_iam_role_policy.consumer]
}
