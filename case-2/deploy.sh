#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-2"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 2 - Parallel Processing"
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

FETCH_FUNCTION="aws-training-stepfunctions-case-2-fetch-data"
echo "   - Deploying FetchData function..."
zip -q case-2-fetch.zip index-fetch-data.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$FETCH_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$FETCH_FUNCTION" \
        --zip-file "fileb://case-2-fetch.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$FETCH_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$FETCH_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-fetch-data.handler" \
        --zip-file "fileb://case-2-fetch.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

FETCH_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$FETCH_FUNCTION" | jq -r .Configuration.FunctionArn)

AGGREGATE_FUNCTION="aws-training-stepfunctions-case-2-aggregate-results"
echo "   - Deploying AggregateResults function..."
zip -q case-2-aggregate.zip index-aggregate-results.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$AGGREGATE_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$AGGREGATE_FUNCTION" \
        --zip-file "fileb://case-2-aggregate.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$AGGREGATE_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$AGGREGATE_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-aggregate-results.handler" \
        --zip-file "fileb://case-2-aggregate.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

AGGREGATE_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$AGGREGATE_FUNCTION" | jq -r .Configuration.FunctionArn)

# Create State Machine
echo ""
echo "3. Creating State Machine..."
STATE_MACHINE_DEF=$(cat state-machine.json | \
    sed "s|\${FetchDataFunctionArn}|$FETCH_ARN|g" | \
    sed "s|\${AggregateResultsFunctionArn}|$AGGREGATE_ARN|g")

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
rm -f case-2-*.zip

# Display summary
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
echo ""
echo "⚡ Lambda Functions:"
echo "   - FetchData: $FETCH_FUNCTION"
echo "   - AggregateResults: $AGGREGATE_FUNCTION"
echo ""
echo "🔄 State Machine ARN:"
echo "$STATE_MACHINE_ARN"
echo ""
echo "📝 Usage:"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"urls\": [\"https://api1.example.com/data\", \"https://api2.example.com/data\", \"https://api3.example.com/data\"]}'"
echo ""
