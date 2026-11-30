import json

from handler import lambda_handler


def sqs_event(*bodies):
    """SQS event as Lambda receives it: messageId m0, m1, ..."""
    records = []
    for i, body in enumerate(bodies):
        raw = body if isinstance(body, str) else json.dumps(body)
        records.append({"messageId": f"m{i}", "body": raw})
    return {"Records": records}


def test_all_ok_returns_no_failures():
    result = lambda_handler(sqs_event({"n": 1}, {"n": 2}), None)
    assert result == {"batchItemFailures": []}


def test_only_failed_message_goes_back_to_queue():
    result = lambda_handler(sqs_event({"n": 1}, {"fail": True}, {"n": 3}), None)
    assert result == {"batchItemFailures": [{"itemIdentifier": "m1"}]}


def test_broken_json_is_a_failure_not_a_crash():
    result = lambda_handler(sqs_event("not json"), None)
    assert result == {"batchItemFailures": [{"itemIdentifier": "m0"}]}
