#!/bin/bash
# WrtAfterAI feeds 更新与安装（CI 主流程备用入口）
cd "$(dirname "$0")/.." || exit 1
./scripts/feeds update -a || exit 1
./scripts/feeds install -a
echo "feeds ready"
