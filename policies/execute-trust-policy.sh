#!/usr/bin/env bash

# Configuration
readonly PROFILE="${AWS_PROFILE:-refactoring}"
readonly ROLE_NAME="aws-training-lambda-basic-exec"

echo "Creating base IAM role for Lambda functions..."

if ! aws --profile "$PROFILE" iam get-role --role-name "$ROLE_NAME" &>/dev/null; then
    aws --profile "$PROFILE" iam create-role \
        --role-name "$ROLE_NAME" \
        --assume-role-policy-document file://trust-policy.json > /dev/null
    
    aws --profile "$PROFILE" iam attach-role-policy \
        --role-name "$ROLE_NAME" \
        --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
    
    echo "✓ Base IAM role created: $ROLE_NAME"
    sleep 5
else
    echo "✓ Base IAM role already exists: $ROLE_NAME"
fi

