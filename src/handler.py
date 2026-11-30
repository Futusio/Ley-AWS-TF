import json


def lambda_handler(event, context):
    failures = []
    for record in event["Records"]:
        try:
            body = json.loads(record["body"])
            print("got chunk:", body)
            if body.get("fail"):
                raise ValueError("broken on purpose")
        except Exception as e:
            print("failed:", record["messageId"], e)
            failures.append({"itemIdentifier": record["messageId"]})
    # partial batch response: only failed records return to the queue
    return {"batchItemFailures": failures}
