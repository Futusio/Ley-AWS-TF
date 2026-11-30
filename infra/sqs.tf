resource "aws_sqs_queue" "dlq" {
  name                      = "ley-chunks-tf-dlq"
  message_retention_seconds = 1209600 # 14 days, longer than the main queue

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_sqs_queue" "main" {
  name                       = "ley-chunks-tf"
  visibility_timeout_seconds = 90     # 6 × Lambda timeout (10 s)
  message_retention_seconds  = 345600 # 4 days

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = 4
  })
}
