#!/bin/bash
LOG_DIR="/home/ec2-user/claude-code/977099011692-estaid/harness-engineering/cloudwatch-practice/.claude"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Bash 호출됨 | tool_input: ${TOOL_INPUT:-unknown}" >> "$LOG_DIR/audit.log"
exit 0
