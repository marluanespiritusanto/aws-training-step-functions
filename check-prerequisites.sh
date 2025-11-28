#!/usr/bin/env bash

# Configuration variables
AWS_PROFILE="${AWS_PROFILE:-refactoring}"

echo "=========================================="
echo "Checking Prerequisites"
echo "=========================================="
echo ""

# Grant execution permissions to scripts
echo -n "✓ Setting execution permissions: "
chmod +x case-1/deploy.sh case-1/cleanup.sh \
        case-2/deploy.sh case-2/cleanup.sh \
        case-3/deploy.sh case-3/cleanup.sh \
        case-4/deploy.sh case-4/cleanup.sh \
        case-5/deploy.sh case-5/cleanup.sh \
        policies/execute-trust-policy.sh 2>/dev/null
echo "OK"
echo ""

# Check AWS CLI
echo -n "✓ AWS CLI: "
if command -v aws &> /dev/null; then
    aws --version | head -n 1
else
    echo "❌ NOT INSTALLED"
    exit 1
fi

# Check AWS Profile
echo -n "✓ AWS Profile '${AWS_PROFILE}': "
if aws --profile "${AWS_PROFILE}" sts get-caller-identity &> /dev/null; then
    echo "OK"
else
    echo "❌ NOT CONFIGURED"
    exit 1
fi

# Check Node.js
echo -n "✓ Node.js: "
if command -v node &> /dev/null; then
    node --version
else
    echo "❌ NOT INSTALLED"
    exit 1
fi

# Check jq
echo -n "✓ jq: "
if command -v jq &> /dev/null; then
    jq --version
else
    echo "❌ NOT INSTALLED - Install with: brew install jq"
    exit 1
fi

echo ""
echo "=========================================="
echo "Executing IAM Trust Policy"
echo "=========================================="
echo ""

# Execute trust policy
if [ -f "policies/execute-trust-policy.sh" ]; then
    cd policies
    ./execute-trust-policy.sh
    cd ..
else
    echo "❌ Trust policy script not found"
    exit 1
fi

echo ""
echo "=========================================="
echo "✅ All prerequisites are ready!"
echo "=========================================="
echo ""
echo "You can now start with any case:"
echo "  cd case-1 && ./deploy.sh"
echo ""
