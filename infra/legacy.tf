removed {
  from = aws_sqs_queue.legacy

  lifecycle {
    destroy = false # drop from state, keep the queue
  }
}
