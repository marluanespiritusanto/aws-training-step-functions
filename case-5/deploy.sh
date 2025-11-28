#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-5"
readonly REQUESTS_TABLE="aws-training-stepfunctions-case-5-requests"
readonly APPROVAL_QUEUE="aws-training-stepfunctions-case-5-approval"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 5 - Human Approval"
echo "=========================================="
echo ""

# 1. Create DynamoDB table
echo "1. Setting up DynamoDB table..."
if ! aws --profile "$PROFILE" dynamodb describe-table --table-name "$REQUESTS_TABLE" &>/dev/null; then
    aws --profile "$PROFILE" dynamodb create-table \
        --table-name "$REQUESTS_TABLE" \
        --attribute-definitions AttributeName=requestId,AttributeType=S \
        --key-schema AttributeName=requestId,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST > /dev/null
    echo "   ✓ Requests table created: $REQUESTS_TABLE"
    aws --profile "$PROFILE" dynamodb wait table-exists --table-name "$REQUESTS_TABLE"
else
    echo "   ✓ Requests table already exists: $REQUESTS_TABLE"
fi

# 2. Create SQS queue
echo ""
echo "2. Setting up SQS queue..."
if ! aws --profile "$PROFILE" sqs get-queue-url --queue-name "$APPROVAL_QUEUE" &>/dev/null 2>&1; then
    QUEUE_URL=$(aws --profile "$PROFILE" sqs create-queue \
        --queue-name "$APPROVAL_QUEUE" \
        --attributes VisibilityTimeout=300 \
        | jq -r .QueueUrl)
    echo "   ✓ Approval queue created: $APPROVAL_QUEUE"
else
    QUEUE_URL=$(aws --profile "$PROFILE" sqs get-queue-url --queue-name "$APPROVAL_QUEUE" | jq -r .QueueUrl)
    echo "   ✓ Approval queue already exists: $APPROVAL_QUEUE"
fi

# Get Lambda role ARN
ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$ROLE_NAME" | jq -r .Role.Arn)

# Ensure Step Functions role exists
echo ""
echo "3. Setting up Step Functions execution role..."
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
        "dynamodb:GetItem",
        "dynamodb:UpdateItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:*:table/${REQUESTS_TABLE}"
    },
    {
      "Effect": "Allow",
      "Action": [
        "sqs:SendMessage",
        "sqs:GetQueueUrl"
      ],
      "Resource": "arn:aws:sqs:us-east-1:*:${APPROVAL_QUEUE}"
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
        "dynamodb:GetItem",
        "dynamodb:UpdateItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:*:table/${REQUESTS_TABLE}"
    },
    {
      "Effect": "Allow",
      "Action": [
        "sqs:SendMessage",
        "sqs:GetQueueUrl"
      ],
      "Resource": "arn:aws:sqs:us-east-1:*:${APPROVAL_QUEUE}"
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
echo "4. Deploying Lambda functions..."

CREATE_FUNCTION="aws-training-stepfunctions-case-5-create-request"
echo "   - Deploying CreateRequest function..."
zip -q case-5-create.zip index-create-request.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$CREATE_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$CREATE_FUNCTION" \
        --zip-file "fileb://case-5-create.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$CREATE_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$CREATE_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-create-request.handler" \
        --zip-file "fileb://case-5-create.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

CREATE_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$CREATE_FUNCTION" | jq -r .Configuration.FunctionArn)

# Create State Machine
echo ""
echo "5. Creating State Machine..."
STATE_MACHINE_DEF=$(cat state-machine.json | \
    sed "s|\${CreateRequestFunctionArn}|$CREATE_ARN|g" | \
    sed "s|\${RequestsTable}|$REQUESTS_TABLE|g" | \
    sed "s|\${ApprovalQueueUrl}|$QUEUE_URL|g")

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
rm -f case-5-*.zip

# Display summary
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
echo ""
echo "🗄️  DynamoDB Table:"
echo "   - Requests: $REQUESTS_TABLE"
echo ""
echo "📬 SQS Queue:"
echo "   - Approval: $APPROVAL_QUEUE"
echo ""
echo "⚡ Lambda Functions:"
echo "   - CreateRequest: $CREATE_FUNCTION"
echo ""
echo "🔗 Direct Integrations:"
echo "   - DynamoDB: putItem, getItem, updateItem (direct)"
echo "   - SQS: sendMessage (direct)"
echo ""
echo "🔄 State Machine ARN:"
echo "$STATE_MACHINE_ARN"
echo ""
echo "📝 Usage:"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"requestId\": \"REQ-001\", \"requesterName\": \"John Doe\", \"amount\": 500, \"reason\": \"Travel expenses\"}'"
echo ""
echo "📋 To approve/reject manually:"
echo "aws dynamodb update-item \\"
echo "  --table-name $REQUESTS_TABLE \\"
echo "  --key '{\"requestId\": {\"S\": \"REQ-001\"}}' \\"
echo "  --update-expression 'SET #status = :status, approverComment = :comment' \\"
echo "  --expression-attribute-names '{\"#status\": \"status\"}' \\"
echo "  --expression-attribute-values '{\":status\": {\"S\": \"APPROVED\"}, \":comment\": {\"S\": \"Approved by manager\"}}' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1"
echo ""
