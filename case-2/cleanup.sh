#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-2"

readonly FUNCTIONS=(
  "aws-training-stepfunctions-case-2-fetch-data"
  "aws-training-stepfunctions-case-2-aggregate-results"
)

echo "=========================================="
echo "Cleaning up Case 2 resources"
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

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""
