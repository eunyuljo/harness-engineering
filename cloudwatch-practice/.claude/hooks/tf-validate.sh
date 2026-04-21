#!/bin/bash
TOOL_OUTPUT_FILE="${TOOL_OUTPUT_FILE:-}"

if [ -z "$TOOL_OUTPUT_FILE" ]; then
  exit 0
fi

FILE_PATH=$(echo "$TOOL_OUTPUT_FILE" | grep -o '[^ ]*\.tf' || true)

if [ -z "$FILE_PATH" ]; then
  exit 0
fi

PROJECT_DIR="/home/ec2-user/claude-code/977099011692-estaid/harness-engineering/cloudwatch-practice/environments/dev"

if [ -d "$PROJECT_DIR" ]; then
  cd "$PROJECT_DIR"
  if [ -f ".terraform/terraform.tfstate" ] || [ -d ".terraform" ]; then
    terraform validate 2>&1 || true
  fi
fi

exit 0
