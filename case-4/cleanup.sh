#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-4"
readonly NOTIFICATION_TOPIC="aws-training-stepfunctions-case-4-notifications"

readonly FUNCTIONS=(
  "aws-training-stepfunctions-case-4-process-email"
  "aws-training-stepfunctions-case-4-generate-summary"
)

echo "=========================================="
echo "Cleaning up Case 4 resources"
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

# Delete SNS topic
echo ""
echo "Deleting SNS topic..."
TOPIC_ARN=$(aws --profile "$PROFILE" sns list-topics 2>/dev/null | jq -r ".Topics[] | select(.TopicArn | contains(\"$NOTIFICATION_TOPIC\")) | .TopicArn" || echo "")
if [ -n "$TOPIC_ARN" ]; then
    aws --profile "$PROFILE" sns delete-topic --topic-arn "$TOPIC_ARN" > /dev/null
    echo "✓ SNS topic deleted"
else
    echo "✓ SNS topic does not exist"
fi

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
