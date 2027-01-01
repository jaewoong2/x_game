#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 077
export AWS_PROFILE=woongs_full AWS_REGION=ap-northeast-2 AWS_PAGER=""
export CHECKPOINT_DISABLE=1
account=$(aws sts get-caller-identity --profile "$AWS_PROFILE" --query Account --output text)
export TF_VAR_account_id="$account"
if [ "${1:-}" = init ]; then
  shift
  exec terraform init -input=false -backend-config="bucket=hanip-tfstate-$account-$AWS_REGION" "$@"
fi
exec terraform "$@"
