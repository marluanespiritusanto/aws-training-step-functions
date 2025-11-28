#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-6"
readonly NOTIFICATION_TOPIC="aws-training-stepfunctions-case-6-notifications"
readonly API_NAME="aws-training-stepfunctions-case-6-api"
readonly API_GATEWAY_ROLE_NAME="aws-training-apigateway-case-6-role"

readonly FUNCTIONS=(
  "aws-training-stepfunctions-case-6-process-email"
  "aws-training-stepfunctions-case-6-generate-summary"
)

echo "=========================================="
echo "Cleaning up Case 6 resources"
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

# Delete API Gateway
echo ""
echo "Deleting API Gateway..."
API_ID=$(aws --profile "$PROFILE" apigateway get-rest-apis 2>/dev/null | jq -r ".items[] | select(.name == \"$API_NAME\") | .id" || echo "")
if [ -n "$API_ID" ]; then
    aws --profile "$PROFILE" apigateway delete-rest-api \
        --rest-api-id "$API_ID" > /dev/null
    echo "✓ API Gateway deleted"
else
    echo "✓ API Gateway does not exist"
fi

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

# Delete API Gateway role
echo ""
echo "Deleting API Gateway role..."
if aws --profile "$PROFILE" iam get-role --role-name "$API_GATEWAY_ROLE_NAME" &>/dev/null; then
    POLICIES=$(aws --profile "$PROFILE" iam list-role-policies --role-name "$API_GATEWAY_ROLE_NAME" | jq -r .PolicyNames[] 2>/dev/null || echo "")
    for policy in $POLICIES; do
        aws --profile "$PROFILE" iam delete-role-policy \
            --role-name "$API_GATEWAY_ROLE_NAME" \
            --policy-name "$policy" > /dev/null 2>&1 || true
    done
    
    aws --profile "$PROFILE" iam delete-role --role-name "$API_GATEWAY_ROLE_NAME" > /dev/null
    echo "✓ API Gateway role deleted"
else
    echo "✓ API Gateway role does not exist"
fi

echo ""
echo "=========================================="
echo "Cleanup complete!"
echo "=========================================="
echo ""

