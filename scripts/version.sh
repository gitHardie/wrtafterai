#!/bin/bash
# WrtAfterAI 版本号生成
# VERSION_NUMBER: 季度代号 YYQn（如 2026-12 → 26Q4），进固件文件名与 Release 标签
# VERSION_CODE:   编译日期 YYYYMMDD（如 20261202），用于 Release 名称区分同季度多次构建
# 与 tools/gen-config.sh 的 calc_version_tag 保持一致

yy=$(date +%y)
quarter=$(( ($(date +%m) - 1) / 3 + 1 ))

echo "VERSION_NUMBER=${yy}Q${quarter}"
echo "VERSION_CODE=$(date +%Y%m%d)"
echo "BUILD_DATE=$(date +%Y-%m-%d)"
echo "BUILD_TIME=$(date +%H:%M:%S)"
