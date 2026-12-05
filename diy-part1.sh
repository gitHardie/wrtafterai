#!/bin/bash
# ============================================================
# WrtAfterAI DIY Part 1（feeds 更新后、下载前）
# 用途：给上游 feed 打构建期补丁，不改动仓库源码
# ============================================================

set -e

# ------------------------------------------------------------
# 修复 ImmortalWrt 25.12 上游 rust 1.96.0 编译失败
# 根因：feeds/packages/lang/rust/Makefile 设 download-ci-llvm=true，
#       但 rustc commit ac68faa 的 CI 制品已被官方删除（404），
#       导致 `make -j` 在 rust [host] 阶段失败。
# 修法：改为从源码编译 LLVM（download-ci-llvm=false），慢但可靠。
# 影响：首次编译 LLVM 约需 20-40 分钟，之后走缓存。
# ------------------------------------------------------------
RUST_MAKEFILE="feeds/packages/lang/rust/Makefile"
if [ -f "$RUST_MAKEFILE" ]; then
    if grep -q 'llvm.download-ci-llvm=true' "$RUST_MAKEFILE"; then
        sed -i 's/llvm\.download-ci-llvm=true/llvm.download-ci-llvm=false/' "$RUST_MAKEFILE"
        echo "[OK] rust: download-ci-llvm=true → false（CI 制品 404 修复）"
    else
        echo "[OK] rust: 已是 download-ci-llvm=false，无需修改"
    fi
else
    echo "[WARN] 未找到 $RUST_MAKEFILE，跳过 rust 补丁"
fi

echo "DIY Part 1 completed"
