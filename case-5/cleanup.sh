#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-5"
readonly REQUESTS_TABLE="aws-training-stepfunctions-case-5-requests"
readonly APPROVAL_QUEUE="aws-training-stepfunctions-case-5-approval"

readonly FUNCTIONS=(
  "aws-training-stepfunctions-case-5-create-request"
)

echo "=========================================="
echo "Cleaning up Case 5 resources"
echo "=========================================="
echo ""

# Delete State Machine
echo "Deleting State Machine..."
if aws --profile "$PROFILE" stepfunctions list-state-machines 2>/dev/null | jq -e ".stateMachines[] | select(.name == \"$STATE_MACHINE_NAME\")" > /dev/null; then
    STATE_MACHINE_ARN=$(aws --profile "$PROFILE" stepfunctions list-state-machines | jq -r ".stateMachines[] | select(.name == \"$STATE_MACHINE_NAME\") | .stateMachineArn")
    aws --profile "$PROFILE" stepfunctions delete-state-machine \
        --state-machine-arn "$STATE_MACHINE_ARN" > /dev/null
    echo "✓ State Machine deleted"
else
    echo "✓ State Machine does not exist"
fi

# Delete Lambda functions
echo ""
echo "Deleting Lambda functions..."
for func in "${FUNCTIONS[@]}"; do
    if aws --profile "$PROFILE" lambda get-function --function-name "$func" &>/dev/null; then
        aws --profile "$PROFILE" lambda delete-function --function-name "$func" > /dev/null
        echo "✓ $func deleted"
    else
        echo "✓ $func does not exist"
    fi
done

# Delete DynamoDB table
echo ""
echo "Deleting DynamoDB table..."
if aws --profile "$PROFILE" dynamodb describe-table --table-name "$REQUESTS_TABLE" &>/dev/null; then
    aws --profile "$PROFILE" dynamodb delete-table --table-name "$REQUESTS_TABLE" > /dev/null
    echo "✓ Requests table deleted"
    aws --profile "$PROFILE" dynamodb wait table-not-exists --table-name "$REQUESTS_TABLE"
else
    echo "✓ Requests table does not exist"
fi

# Delete SQS queue
echo ""
echo "Deleting SQS queue..."
if aws --profile "$PROFILE" sqs get-queue-url --queue-name "$APPROVAL_QUEUE" &>/dev/null 2>&1; then
    QUEUE_URL=$(aws --profile "$PROFILE" sqs get-queue-url --queue-name "$APPROVAL_QUEUE" | jq -r .QueueUrl)
    aws --profile "$PROFILE" sqs delete-queue --queue-url "$QUEUE_URL" > /dev/null
    echo "✓ Approval queue deleted"
else
    echo "✓ Approval queue does not exist"
fi

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
