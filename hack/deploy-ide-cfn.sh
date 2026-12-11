#!/bin/bash

set -e

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

source $SCRIPT_DIR/lib/common-env.sh

outfile=$(mktemp)

bash $SCRIPT_DIR/build-ide-cfn.sh $outfile

REPOSITORY_OWNER=${REPOSITORY_OWNER:-"aws-samples"}
REPOSITORY_NAME=${REPOSITORY_NAME:-"eks-workshop-v2"}
REPOSITORY_REF=${REPOSITORY_REF:-"main"}

source $SCRIPT_DIR/lib/resolve-source-ip.sh

# Events deploy the IDE with this set to "true", which tells labs that the
# pre-provisioned resources already exist. Default to the self-service value so
# an unqualified deploy behaves like a learner's own account.
RESOURCES_PRECREATED=${RESOURCES_PRECREATED:-"false"}

STACK_NAME="$EKS_CLUSTER_NAME-cfn"

# The built template is larger than the 51,200-byte limit for inline templates,
# so it is staged in a private bucket. Set CFN_TEMPLATE_BUCKET to use an existing one.
if [ -z "${CFN_TEMPLATE_BUCKET:-}" ]; then
  ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
  CFN_TEMPLATE_BUCKET="eks-workshop-ide-cfn-${ACCOUNT_ID}-${AWS_REGION}"

  if ! aws s3api head-bucket --bucket "$CFN_TEMPLATE_BUCKET" --expected-bucket-owner "$ACCOUNT_ID" > /dev/null 2>&1; then
    echo "Creating template bucket $CFN_TEMPLATE_BUCKET"
    if [ "$AWS_REGION" = "us-east-1" ]; then
      aws s3api create-bucket --bucket "$CFN_TEMPLATE_BUCKET" > /dev/null
    else
      aws s3api create-bucket --bucket "$CFN_TEMPLATE_BUCKET" \
        --create-bucket-configuration LocationConstraint="$AWS_REGION" > /dev/null
    fi
    aws s3api wait bucket-exists --bucket "$CFN_TEMPLATE_BUCKET"
    aws s3api put-public-access-block --bucket "$CFN_TEMPLATE_BUCKET" \
      --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    aws s3api put-bucket-lifecycle-configuration --bucket "$CFN_TEMPLATE_BUCKET" \
      --lifecycle-configuration '{"Rules":[{"ID":"expire-templates","Status":"Enabled","Filter":{},"Expiration":{"Days":7}}]}' > /dev/null
  fi
fi

aws cloudformation deploy --stack-name "$STACK_NAME" \
  --capabilities CAPABILITY_NAMED_IAM --disable-rollback --template-file $outfile \
  --s3-bucket "$CFN_TEMPLATE_BUCKET" --s3-prefix "$STACK_NAME" \
  --parameter-overrides \
    RepositoryOwner="$REPOSITORY_OWNER" \
    RepositoryName="$REPOSITORY_NAME" \
    RepositoryRef="$REPOSITORY_REF" \
    ResourcesPrecreated="$RESOURCES_PRECREATED" \
    InboundCIDR="$BASE_INBOUND_CIDRS"

if [ -z "$CI" ]; then
  IDE_URL=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
    --query 'Stacks[0].Outputs[?OutputKey==`IdeUrl`].OutputValue' --output text)

  IDE_PASSWORD=$(aws secretsmanager get-secret-value \
    --secret-id "$STACK_NAME-password" --query 'SecretString' --output text | jq -r '.password')

  echo ""
  echo "IDE URL:      $IDE_URL"
  echo "IDE Password: $IDE_PASSWORD"
fi
