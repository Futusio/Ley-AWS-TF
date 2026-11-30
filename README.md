# Ley on AWS

Serverless ingestion backbone for **Ley**, a pet project: a RAG assistant that answers questions
about Spain's digital nomad residence rules (Ley 14/2013, as amended by Ley 28/2022).

This repository holds the infrastructure that moves document chunks from the parser to the
indexer. Everything is defined in Terraform.

## Architecture

```
producer ──► SQS ley-chunks-tf ──► Lambda chunk-consumer-tf ──► (indexer, next step)
                    │ after 4 failed receives
                    ▼
             SQS ley-chunks-tf-dlq ──► CloudWatch alarm (visible > 0) ──► SNS ──► email
```

| Component | Decision | Why |
|---|---|---|
| Main queue | visibility timeout 90 s = 6 × Lambda timeout | a slow batch is not redelivered while it is still being processed |
| Redrive | `maxReceiveCount = 4` → DLQ | a poison message stops retrying and is isolated |
| DLQ | 14-day retention, longer than the main queue (4 days); `prevent_destroy` | time to investigate and redrive, no accidental deletion |
| Consumer | `ReportBatchItemFailures` (partial batch response) | only the failed records go back to the queue, not the whole batch |
| Alarm | `ApproximateNumberOfMessagesVisible` on the DLQ, not `NumberOfMessagesSent` | messages moved by redrive are not counted as sent, so that metric stays at 0 |
| IAM | consumer role scoped to one queue ARN and one log group | least privilege |
| Logs | explicit log group, 7-day retention | the default is "never expire" |
| State | S3 backend with native lock file (`use_lockfile`) | no DynamoDB lock table needed (Terraform ≥ 1.10) |
| Tags | `default_tags` on the provider | every resource is traceable to the project |

## Layout

```
infra/   Terraform: queues, Lambda, IAM, alarm, backend
src/     Lambda handler (Python 3.13)
```

## Run

```bash
cd infra
echo 'alert_email = "you@example.com"' > terraform.tfvars   # not committed
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Send a message that fails on purpose, then watch it reach the DLQ and trigger the alarm:

```bash
aws sqs send-message --queue-url "$(terraform output -raw queue_url)" \
  --message-body '{"chunk_id": "test-1", "fail": true}'
```

## Roadmap

- [ ] CI/CD in GitHub Actions: tests and `terraform plan` on pull requests, `apply` on `main`
      behind a manual approval, AWS access through OIDC (no long-lived keys)
- [ ] Indexer: embeddings and a vector store behind the consumer
- [ ] Ingestion API in front of the queue
