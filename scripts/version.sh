#!/bin/bash
# WrtAfterAI 版本号生成：YY.ww（年.周），如 26.41
echo "VERSION_NUMBER=$(date +%y.%V)"
echo "VERSION_CODE=$(date +%Y%m%d)"
echo "BUILD_DATE=$(date +%Y-%m-%d)"
echo "BUILD_TIME=$(date +%H:%M:%S)"
