#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-1"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 1 - Retry Pattern"
echo "=========================================="
echo ""

# Get Lambda role ARN
ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$ROLE_NAME" | jq -r .Role.Arn)

# Ensure Step Functions role exists
echo "1. Setting up Step Functions execution role..."
if ! aws --profile "$PROFILE" iam get-role --role-name "$STEP_FUNCTIONS_ROLE_NAME" &>/dev/null; then
    TRUST_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "states.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam create-role \
        --role-name "$STEP_FUNCTIONS_ROLE_NAME" \
        --assume-role-policy-document "$TRUST_POLICY" > /dev/null
    
    LAMBDA_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["lambda:InvokeFunction"],
      "Resource": "*"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam put-role-policy \
        --role-name "$STEP_FUNCTIONS_ROLE_NAME" \
        --policy-name "InvokeLambdaPolicy" \
        --policy-document "$LAMBDA_POLICY" > /dev/null
    
    echo "   ✓ Step Functions role created"
    sleep 5
else
    echo "   ✓ Step Functions role already exists"
fi

STEP_FUNCTIONS_ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$STEP_FUNCTIONS_ROLE_NAME" | jq -r .Role.Arn)

# Deploy Lambda functions
echo ""
echo "2. Deploying Lambda functions..."

CHECK_FUNCTION="aws-training-stepfunctions-case-1-check-service"
echo "   - Deploying CheckService function..."
zip -q case-1-check.zip index-check-service.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$CHECK_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$CHECK_FUNCTION" \
        --zip-file "fileb://case-1-check.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$CHECK_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$CHECK_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-check-service.handler" \
        --zip-file "fileb://case-1-check.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

CHECK_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$CHECK_FUNCTION" | jq -r .Configuration.FunctionArn)

NOTIFY_FUNCTION="aws-training-stepfunctions-case-1-notify-ready"
echo "   - Deploying NotifyReady function..."
zip -q case-1-notify.zip index-notify-ready.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$NOTIFY_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$NOTIFY_FUNCTION" \
        --zip-file "fileb://case-1-notify.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$NOTIFY_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$NOTIFY_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-notify-ready.handler" \
        --zip-file "fileb://case-1-notify.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

NOTIFY_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$NOTIFY_FUNCTION" | jq -r .Configuration.FunctionArn)

# Create State Machine
echo ""
echo "3. Creating State Machine..."
STATE_MACHINE_DEF=$(cat state-machine.json | \
    sed "s|\${CheckServiceFunctionArn}|$CHECK_ARN|g" | \
    sed "s|\${NotifyReadyFunctionArn}|$NOTIFY_ARN|g")

if aws --profile "$PROFILE" stepfunctions list-state-machines 2>/dev/null | jq -e ".stateMachines[] | select(.name == \"$STATE_MACHINE_NAME\")" > /dev/null; then
    STATE_MACHINE_ARN=$(aws --profile "$PROFILE" stepfunctions list-state-machines | jq -r ".stateMachines[] | select(.name == \"$STATE_MACHINE_NAME\") | .stateMachineArn")
    aws --profile "$PROFILE" stepfunctions update-state-machine \
        --state-machine-arn "$STATE_MACHINE_ARN" \
        --definition "$STATE_MACHINE_DEF" > /dev/null
    echo "   ✓ State Machine updated"
else
    STATE_MACHINE_ARN=$(aws --profile "$PROFILE" stepfunctions create-state-machine \
        --name "$STATE_MACHINE_NAME" \
        --definition "$STATE_MACHINE_DEF" \
        --role-arn "$STEP_FUNCTIONS_ROLE_ARN" \
        --type STANDARD | jq -r .stateMachineArn)
    echo "   ✓ State Machine created"
fi

# Cleanup
rm -f case-1-*.zip

# Display summary
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
echo ""
echo "⚡ Lambda Functions:"
echo "   - CheckService: $CHECK_FUNCTION"
echo "   - NotifyReady: $NOTIFY_FUNCTION"
echo ""
echo "🔄 State Machine ARN:"
echo "$STATE_MACHINE_ARN"
echo ""
echo "📝 Usage:"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"serviceName\": \"payment-api\"}'"
echo ""
