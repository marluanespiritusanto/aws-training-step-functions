#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly API_GATEWAY_ROLE_NAME="aws-training-apigateway-case-6-role"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-6"
readonly NOTIFICATION_TOPIC="aws-training-stepfunctions-case-6-notifications"
readonly API_NAME="aws-training-stepfunctions-case-6-api"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 6 - API Gateway + Step Functions"
echo "=========================================="
echo ""

# 1. Create SNS topic
echo "1. Setting up SNS topic..."
if ! aws --profile "$PROFILE" sns list-topics 2>/dev/null | jq -e ".Topics[] | select(.TopicArn | contains(\"$NOTIFICATION_TOPIC\"))" > /dev/null; then
    TOPIC_ARN=$(aws --profile "$PROFILE" sns create-topic \
        --name "$NOTIFICATION_TOPIC" \
        | jq -r .TopicArn)
    echo "   ✓ SNS topic created: $NOTIFICATION_TOPIC"
else
    TOPIC_ARN=$(aws --profile "$PROFILE" sns list-topics | jq -r ".Topics[] | select(.TopicArn | contains(\"$NOTIFICATION_TOPIC\")) | .TopicArn")
    echo "   ✓ SNS topic already exists: $NOTIFICATION_TOPIC"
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
      "Action": ["sns:Publish"],
      "Resource": "${TOPIC_ARN}"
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
      "Action": ["sns:Publish"],
      "Resource": "${TOPIC_ARN}"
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

PROCESS_FUNCTION="aws-training-stepfunctions-case-6-process-email"
echo "   - Deploying ProcessEmail function..."
zip -q case-6-process.zip index-process-email.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$PROCESS_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$PROCESS_FUNCTION" \
        --zip-file "fileb://case-6-process.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$PROCESS_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$PROCESS_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-process-email.handler" \
        --zip-file "fileb://case-6-process.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

PROCESS_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$PROCESS_FUNCTION" | jq -r .Configuration.FunctionArn)

SUMMARY_FUNCTION="aws-training-stepfunctions-case-6-generate-summary"
echo "   - Deploying GenerateSummary function..."
zip -q case-6-summary.zip index-generate-summary.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$SUMMARY_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$SUMMARY_FUNCTION" \
        --zip-file "fileb://case-6-summary.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$SUMMARY_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$SUMMARY_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-generate-summary.handler" \
        --zip-file "fileb://case-6-summary.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

SUMMARY_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$SUMMARY_FUNCTION" | jq -r .Configuration.FunctionArn)

# Create State Machine
echo ""
echo "4. Creating State Machine..."
STATE_MACHINE_DEF=$(cat state-machine.json | \
    sed "s|\${ProcessEmailFunctionArn}|$PROCESS_ARN|g" | \
    sed "s|\${GenerateSummaryFunctionArn}|$SUMMARY_ARN|g" | \
    sed "s|\${NotificationTopicArn}|$TOPIC_ARN|g")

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

# Create API Gateway role
echo ""
echo "5. Setting up API Gateway execution role..."
if ! aws --profile "$PROFILE" iam get-role --role-name "$API_GATEWAY_ROLE_NAME" &>/dev/null; then
    API_GATEWAY_TRUST_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "apigateway.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam create-role \
        --role-name "$API_GATEWAY_ROLE_NAME" \
        --assume-role-policy-document "$API_GATEWAY_TRUST_POLICY" > /dev/null
    
    API_GATEWAY_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "states:StartExecution"
      ],
      "Resource": "${STATE_MACHINE_ARN}"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam put-role-policy \
        --role-name "$API_GATEWAY_ROLE_NAME" \
        --policy-name "APIGatewayPermissions" \
        --policy-document "$API_GATEWAY_POLICY" > /dev/null
    
    echo "   ✓ API Gateway role created"
    sleep 5
else
    # Update policy
    API_GATEWAY_POLICY=$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "states:StartExecution"
      ],
      "Resource": "${STATE_MACHINE_ARN}"
    }
  ]
}
EOF
)
    
    aws --profile "$PROFILE" iam put-role-policy \
        --role-name "$API_GATEWAY_ROLE_NAME" \
        --policy-name "APIGatewayPermissions" \
        --policy-document "$API_GATEWAY_POLICY" > /dev/null
    echo "   ✓ API Gateway role already exists"
fi

API_GATEWAY_ROLE_ARN=$(aws --profile "$PROFILE" iam get-role --role-name "$API_GATEWAY_ROLE_NAME" | jq -r .Role.Arn)

# Create API Gateway REST API
echo ""
echo "6. Creating API Gateway REST API..."
if ! aws --profile "$PROFILE" apigateway get-rest-apis 2>/dev/null | jq -e ".items[] | select(.name == \"$API_NAME\")" > /dev/null; then
    API_ID=$(aws --profile "$PROFILE" apigateway create-rest-api \
        --name "$API_NAME" \
        --description "API Gateway endpoint for Step Functions Case 6" \
        --endpoint-configuration types=REGIONAL | jq -r .id)
    echo "   ✓ API Gateway created: $API_ID"
else
    API_ID=$(aws --profile "$PROFILE" apigateway get-rest-apis | jq -r ".items[] | select(.name == \"$API_NAME\") | .id")
    echo "   ✓ API Gateway already exists: $API_ID"
fi

# Get root resource ID
ROOT_RESOURCE_ID=$(aws --profile "$PROFILE" apigateway get-resources \
    --rest-api-id "$API_ID" | jq -r '.items[] | select(.path == "/") | .id')

# Create /process-emails resource
echo ""
echo "7. Creating API Gateway resources and methods..."
PROCESS_RESOURCE=$(aws --profile "$PROFILE" apigateway get-resources \
    --rest-api-id "$API_ID" | jq -r ".items[] | select(.path == \"/process-emails\") | .id" || echo "")

if [ -z "$PROCESS_RESOURCE" ]; then
    PROCESS_RESOURCE=$(aws --profile "$PROFILE" apigateway create-resource \
        --rest-api-id "$API_ID" \
        --parent-id "$ROOT_RESOURCE_ID" \
        --path-part "process-emails" | jq -r .id)
    echo "   ✓ Resource /process-emails created"
else
    echo "   ✓ Resource /process-emails already exists"
fi

# Create POST method
aws --profile "$PROFILE" apigateway put-method \
    --rest-api-id "$API_ID" \
    --resource-id "$PROCESS_RESOURCE" \
    --http-method POST \
    --authorization-type NONE > /dev/null 2>&1 || true

# Create integration with Step Functions
INTEGRATION_URI="arn:aws:apigateway:us-east-1:states:action/StartExecution"
INTEGRATION_REQUEST_TEMPLATE=$(cat <<'TEMPLATE'
{
  "stateMachineArn": "${STATE_MACHINE_ARN}",
  "input": "$util.escapeJavaScript($input.json('$'))"
}
TEMPLATE
)

# Replace placeholder with actual ARN
INTEGRATION_REQUEST_TEMPLATE=$(echo "$INTEGRATION_REQUEST_TEMPLATE" | sed "s|\${STATE_MACHINE_ARN}|${STATE_MACHINE_ARN}|g")

aws --profile "$PROFILE" apigateway put-integration \
    --rest-api-id "$API_ID" \
    --resource-id "$PROCESS_RESOURCE" \
    --http-method POST \
    --type AWS \
    --integration-http-method POST \
    --uri "$INTEGRATION_URI" \
    --credentials "$API_GATEWAY_ROLE_ARN" \
    --request-templates "{\"application/json\": $(echo "$INTEGRATION_REQUEST_TEMPLATE" | jq -c -sR .)}" > /dev/null

echo "   ✓ POST method and integration created"

# Create method response
aws --profile "$PROFILE" apigateway put-method-response \
    --rest-api-id "$API_ID" \
    --resource-id "$PROCESS_RESOURCE" \
    --http-method POST \
    --status-code 200 \
    --response-models '{"application/json": "Empty"}' > /dev/null 2>&1 || true

# Create integration response
# Simple template that passes through the Step Functions response
RESPONSE_TEMPLATE='$input.json('"'"'$'"'"')'

aws --profile "$PROFILE" apigateway put-integration-response \
    --rest-api-id "$API_ID" \
    --resource-id "$PROCESS_RESOURCE" \
    --http-method POST \
    --status-code 200 \
    --response-templates "{\"application/json\": $(echo "$RESPONSE_TEMPLATE" | jq -c -sR .)}" > /dev/null 2>&1 || true

# Deploy API
echo ""
echo "8. Deploying API Gateway..."
STAGE_NAME="prod"
if ! aws --profile "$PROFILE" apigateway get-stages \
    --rest-api-id "$API_ID" 2>/dev/null | jq -e ".item[] | select(.stageName == \"$STAGE_NAME\")" > /dev/null; then
    aws --profile "$PROFILE" apigateway create-deployment \
        --rest-api-id "$API_ID" \
        --stage-name "$STAGE_NAME" > /dev/null
    echo "   ✓ API deployed to stage: $STAGE_NAME"
else
    aws --profile "$PROFILE" apigateway create-deployment \
        --rest-api-id "$API_ID" \
        --stage-name "$STAGE_NAME" > /dev/null
    echo "   ✓ API redeployed to stage: $STAGE_NAME"
fi

# Get API endpoint URL
ACCOUNT_ID=$(aws --profile "$PROFILE" sts get-caller-identity | jq -r .Account)
API_ENDPOINT="https://${API_ID}.execute-api.us-east-1.amazonaws.com/${STAGE_NAME}/process-emails"

# Cleanup
rm -f case-6-*.zip

# Display summary
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
echo ""
echo "📢 SNS Topic:"
echo "   - Notifications: $NOTIFICATION_TOPIC"
echo "   - ARN: $TOPIC_ARN"
echo ""
echo "⚡ Lambda Functions:"
echo "   - ProcessEmail: $PROCESS_FUNCTION"
echo "   - GenerateSummary: $SUMMARY_FUNCTION"
echo ""
echo "🔗 Direct Integration:"
echo "   - SNS: publish (direct)"
echo ""
echo "🔄 State Machine ARN:"
echo "$STATE_MACHINE_ARN"
echo ""
echo "🌐 API Gateway Endpoint:"
echo "   POST $API_ENDPOINT"
echo ""
echo "📝 Usage (via HTTP):"
echo "curl -X POST '$API_ENDPOINT' \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -d '{\"emails\": [{\"email\": \"user1@example.com\", \"message\": \"Hello 1\"}, {\"email\": \"user2@example.com\", \"message\": \"Hello 2\"}, {\"email\": \"user3@example.com\", \"message\": \"Hello 3\"}]}'"
echo ""
echo "📝 Usage (via AWS CLI):"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"emails\": [{\"email\": \"user1@example.com\", \"message\": \"Hello 1\"}, {\"email\": \"user2@example.com\", \"message\": \"Hello 2\"}, {\"email\": \"user3@example.com\", \"message\": \"Hello 3\"}]}'"
echo ""

