#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-3"
readonly USERS_TABLE="aws-training-stepfunctions-case-3-users"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 3 - Choice + DynamoDB"
echo "=========================================="
echo ""

# 1. Create DynamoDB table
echo "1. Setting up DynamoDB table..."
if ! aws --profile "$PROFILE" dynamodb describe-table --table-name "$USERS_TABLE" &>/dev/null; then
    aws --profile "$PROFILE" dynamodb create-table \
        --table-name "$USERS_TABLE" \
        --attribute-definitions AttributeName=userId,AttributeType=S \
        --key-schema AttributeName=userId,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST > /dev/null
    echo "   ✓ Users table created: $USERS_TABLE"
    aws --profile "$PROFILE" dynamodb wait table-exists --table-name "$USERS_TABLE"
else
    echo "   ✓ Users table already exists: $USERS_TABLE"
fi

# Get Lambda role ARN
ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$ROLE_NAME" | jq -r .Role.Arn)

# Ensure Step Functions role exists
echo ""
echo "2. Setting up Step Functions execution role..."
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
    
    STEP_FUNCTIONS_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["lambda:InvokeFunction"],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem",
        "dynamodb:GetItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:*:table/${USERS_TABLE}"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam put-role-policy \
        --role-name "$STEP_FUNCTIONS_ROLE_NAME" \
        --policy-name "StepFunctionsPermissions" \
        --policy-document "$STEP_FUNCTIONS_POLICY" > /dev/null
    
    echo "   ✓ Step Functions role created"
    sleep 5
else
    # Update policy
    STEP_FUNCTIONS_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["lambda:InvokeFunction"],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem",
        "dynamodb:GetItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:*:table/${USERS_TABLE}"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam put-role-policy \
        --role-name "$STEP_FUNCTIONS_ROLE_NAME" \
        --policy-name "StepFunctionsPermissions" \
        --policy-document "$STEP_FUNCTIONS_POLICY" > /dev/null
    echo "   ✓ Step Functions role already exists"
fi

STEP_FUNCTIONS_ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$STEP_FUNCTIONS_ROLE_NAME" | jq -r .Role.Arn)

# Deploy Lambda functions
echo ""
echo "3. Deploying Lambda functions..."

VALIDATE_FUNCTION="aws-training-stepfunctions-case-3-validate-data"
echo "   - Deploying ValidateData function..."
zip -q case-3-validate.zip index-validate-data.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$VALIDATE_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$VALIDATE_FUNCTION" \
        --zip-file "fileb://case-3-validate.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$VALIDATE_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$VALIDATE_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-validate-data.handler" \
        --zip-file "fileb://case-3-validate.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

VALIDATE_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$VALIDATE_FUNCTION" | jq -r .Configuration.FunctionArn)

# Create State Machine
echo ""
echo "4. Creating State Machine..."
STATE_MACHINE_DEF=$(cat state-machine.json | \
    sed "s|\${ValidateDataFunctionArn}|$VALIDATE_ARN|g" | \
    sed "s|\${UsersTable}|$USERS_TABLE|g")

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
rm -f case-3-*.zip

# Display summary
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
echo ""
echo "🗄️  DynamoDB Table:"
echo "   - Users: $USERS_TABLE"
echo ""
echo "⚡ Lambda Functions:"
echo "   - ValidateData: $VALIDATE_FUNCTION"
echo ""
echo "🔗 Direct Integration:"
echo "   - DynamoDB: putItem (direct)"
echo ""
echo "🔄 State Machine ARN:"
echo "$STATE_MACHINE_ARN"
echo ""
echo "📝 Usage (valid data):"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"userId\": \"user-123\", \"email\": \"user@example.com\", \"age\": 25}'"
echo ""
echo "📝 Usage (invalid data - will be rejected):"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"userId\": \"user-456\", \"email\": \"user@example.com\", \"age\": 15}'"
echo ""
