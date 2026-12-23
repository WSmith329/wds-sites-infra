import html
import json
import os
import re
import boto3

from string import Template

from botocore.exceptions import ClientError

ses = boto3.client("ses")
s3 = boto3.client("s3")

MAX_FIELD_LENGTH = 5000
MAX_SUBJECT_NAME_LENGTH = 100
MAX_EMAIL_LENGTH = 254

# One plain ASCII address. Strict, because SES rejects the whole email if Reply-To is malformed
EMAIL_PATTERN = re.compile(
    r"[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*"
    r"@([A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]([A-Za-z0-9-]*[A-Za-z0-9])"
)


def _response(status_code: int, message: str) -> dict:
    return {
        "statusCode": status_code,
        "body": json.dumps({
            "message": message
        })
    }


def _parse_body(event: dict) -> dict | None:
    try:
        body = json.loads(event.get("body") or "")
    except ValueError:
        return None

    return body if isinstance(body, dict) else None


def _is_valid_email(email: str) -> bool:
    return len(email) <= MAX_EMAIL_LENGTH and EMAIL_PATTERN.fullmatch(email) is not None


def _get_email_html(template_key: str, substitutions: dict) -> str:
    resources_bucket = os.environ["RESOURCES_BUCKET"]
    template_content = s3.get_object(Bucket=resources_bucket, Key=template_key)["Body"].read().decode("utf-8")
    escaped = {
        key: html.escape(str(value)[:MAX_FIELD_LENGTH])
        for key, value in substitutions.items()
    }
    return Template(template_content).safe_substitute(escaped)


def _send_email(to_email: str, subject: str, body_html: str, reply_to: str | None = None) -> None:
    from_email = os.environ["FROM_EMAIL"]
    if from_display_name := os.environ.get("FROM_DISPLAY_NAME"):
        from_email = f"{from_display_name} <{from_email}>"

    optional = {"ReplyToAddresses": [reply_to]} if reply_to else {}

    ses.send_email(
        Source=from_email,
        Destination={
            "ToAddresses": [to_email]
        },
        Message={
            "Subject": {
                "Data": subject
            },
            "Body": {
                "Html": {
                    "Data": body_html
                }
            }
        },
        **optional
    )


def _send_receipt(email: str) -> None:
    receipt_template_key = os.environ.get("ENQUIRY_RECEIPT_TEMPLATE_KEY")
    if not receipt_template_key or not _is_valid_email(email):
        return

    # Anyone can enter someone else's address, so the receipt never includes what was typed.
    # The owner already has the enquiry by now, so a failed receipt must not fail the request.
    try:
        _send_email(email, "We've received your enquiry", _get_email_html(receipt_template_key, {}))
    except ClientError as error:
        # Log only the code: the full message can contain the person's email address
        print(f"Could not send the receipt: {error.response['Error']['Code']}")


def lambda_handler(event, context):
    body = _parse_body(event)
    if body is None:
        return _response(400, "Invalid request body")

    # Hidden form field that people can't see. Report success so bots don't learn they were caught.
    if body.get("website"):
        print("Dropped an enquiry: spam trap field was filled in")
        return _response(200, "Enquiry received")

    name = body.get("name")
    email = body.get("email")

    if not all(isinstance(value, str) and value.strip() for value in [name, email]):
        return _response(400, "Missing required fields")

    email = email.strip()
    # A mistyped address must not stop the enquiry reaching the owner
    reply_to = email if _is_valid_email(email) else None

    subject_name = " ".join(name.split())[:MAX_SUBJECT_NAME_LENGTH]
    enquiry_form_html = _get_email_html(os.environ["ENQUIRY_FORM_TEMPLATE_KEY"], body)

    _send_email(os.environ["OWNER_EMAIL"], f"New enquiry from {subject_name}", enquiry_form_html, reply_to)
    _send_receipt(email)

    return _response(200, "Enquiry received")
