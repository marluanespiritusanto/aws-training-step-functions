#!/usr/bin/env bash
set -euo pipefail

# Configuration
readonly PROFILE="refactoring"
readonly ROLE_NAME="aws-training-lambda-basic-exec"
readonly STEP_FUNCTIONS_ROLE_NAME="aws-training-stepfunctions-exec"
readonly STATE_MACHINE_NAME="aws-training-stepfunctions-case-4"
readonly NOTIFICATION_TOPIC="aws-training-stepfunctions-case-4-notifications"
readonly RUNTIME="nodejs20.x"

echo "=========================================="
echo "Deploying Case 4 - Map + SNS"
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

PROCESS_FUNCTION="aws-training-stepfunctions-case-4-process-email"
echo "   - Deploying ProcessEmail function..."
zip -q case-4-process.zip index-process-email.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$PROCESS_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$PROCESS_FUNCTION" \
        --zip-file "fileb://case-4-process.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$PROCESS_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$PROCESS_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-process-email.handler" \
        --zip-file "fileb://case-4-process.zip" \
        --timeout 30 \
        --memory-size 256 > /dev/null
fi

PROCESS_ARN=$(aws --profile "$PROFILE" lambda get-function --function-name "$PROCESS_FUNCTION" | jq -r .Configuration.FunctionArn)

SUMMARY_FUNCTION="aws-training-stepfunctions-case-4-generate-summary"
echo "   - Deploying GenerateSummary function..."
zip -q case-4-summary.zip index-generate-summary.js package.json

if aws --profile "$PROFILE" lambda get-function --function-name "$SUMMARY_FUNCTION" &>/dev/null; then
    aws --profile "$PROFILE" lambda update-function-code \
        --function-name "$SUMMARY_FUNCTION" \
        --zip-file "fileb://case-4-summary.zip" > /dev/null
    aws --profile "$PROFILE" lambda wait function-updated --function-name "$SUMMARY_FUNCTION"
else
    aws --profile "$PROFILE" lambda create-function \
        --function-name "$SUMMARY_FUNCTION" \
        --runtime "$RUNTIME" \
        --role "$ROLE_ARN" \
        --handler "index-generate-summary.handler" \
        --zip-file "fileb://case-4-summary.zip" \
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

# Cleanup
rm -f case-4-*.zip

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
echo "📝 Usage:"
echo "aws stepfunctions start-execution \\"
echo "  --state-machine-arn '$STATE_MACHINE_ARN' \\"
echo "  --profile $PROFILE \\"
echo "  --region us-east-1 \\"
echo "  --input '{\"emails\": [{\"email\": \"user1@example.com\", \"message\": \"Hello 1\"}, {\"email\": \"user2@example.com\", \"message\": \"Hello 2\"}, {\"email\": \"user3@example.com\", \"message\": \"Hello 3\"}]}'"
echo ""
