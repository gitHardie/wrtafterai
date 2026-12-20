#!/bin/bash
# ============================================================
# build-local.sh — WrtAfterAI 本地一键编译（WSL / Linux）
#
# 前提：
#   - 两个仓库已 clone：~/DevSource/wrtafterai 与 ~/DevSource/wrtafterai-package
#   - 编译依赖已安装（build-essential flex bison gawk gettext 等）
#   - 编译产物目录：~/openwrt（可自定义）
#
# 用法：
#   bash scripts/build-local.sh            # 完整编译
#   bash scripts/build-local.sh --skip-download   # 已 download 过时跳过下载步骤
#   bash scripts/build-local.sh --skip-feeds      # 增量编译时跳过 feeds 更新（网络不稳时有用）
#   bash scripts/build-local.sh --clean    # 先 make clean 再编译
#
# 设计要点：
#   - feeds 用 src-link 指向本地两个仓库，改一处源码立即生效，无需提交
#   - 自有包通过 src-link 挂进构建树（否则 defconfig 静默丢弃）
#   - make defconfig 后逐项校验关键包，缺失立即失败，不出残缺固件
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HW_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PKG_ROOT="$(cd "$HW_ROOT/.." && pwd)/wrtafterai-package"
BUILD_ROOT="${HOME}/openwrt"
BASE_URL="https://github.com/immortalwrt/immortalwrt.git"
BASE_BRANCH="openwrt-25.12"

SKIP_DOWNLOAD=0
SKIP_FEEDS=0
CLEAN_BUILD=0
for arg in "$@"; do
    case "$arg" in
        --skip-download) SKIP_DOWNLOAD=1 ;;
        --skip-feeds) SKIP_FEEDS=1 ;;
        --clean) CLEAN_BUILD=1 ;;
        *) echo "未知参数: $arg"; exit 1 ;;
    esac
done

say() { echo -e "\n\033[1;36m==>\033[0m $*"; }
fail() { echo -e "\033[1;31m❌ $*\033[0m"; exit 1; }

say "步骤 0/7 环境自检"
for d in "$HW_ROOT/.git" "$PKG_ROOT/.git"; do
    [ -d "$d" ] || fail "缺少仓库: $d"
done
cpus=$(nproc)
echo "  CPU: ${cpus} 核 | 内存: $(free -h | awk '/^Mem:/{print $2}') | 磁盘可用: $(df -h "$HOME" | tail -1 | awk '{print $4}')"

# ---------- 1. 基座 ----------
say "步骤 1/7 准备 ImmortalWrt 25.12 基座"
if [ ! -d "$BUILD_ROOT/.git" ]; then
    echo "  克隆基座到 $BUILD_ROOT ..."
    git clone --depth 1 -b "$BASE_BRANCH" "$BASE_URL" "$BUILD_ROOT"
else
    echo "  基座已存在: $BUILD_ROOT"
fi
cd "$BUILD_ROOT"

# ---------- 2. feeds ----------
say "步骤 2/7 配置 feeds（src-link 指向本地仓库）"
# 每次都重写 feeds.conf.default（保证配置源最新）
cp "$HW_ROOT/feeds.conf.default" feeds.conf.default
# 把 wrtafterai feed 从 src-git 换成本地 src-link
sed -i "s#^src-git wrtafterai .*#src-link wrtafterai ${PKG_ROOT}#" feeds.conf.default
# 追加自有包 feed（About 页 + 首启配置）
grep -q '^src-link wrtafterai_local ' feeds.conf.default || \
    echo "src-link wrtafterai_local ${HW_ROOT}/package/wrtafterai" >> feeds.conf.default
echo "  feeds.conf.default:"
grep -v '^#' feeds.conf.default | grep -v '^$' | sed 's/^/    /'

if [ "$SKIP_FEEDS" -eq 1 ] && [ -d feeds/packages ]; then
    echo "  --skip-feeds：跳过远程 feeds 更新，仅刷新本地 src-link 索引"
    # src-link 的包目录变化不会自动反映到旧 feeds index；新增包时必须显式刷新，
    # 否则 make defconfig 会把 .config.seed 中的新包静默丢弃。
    ./scripts/feeds update wrtafterai || fail "本地 wrtafterai feed 索引刷新失败"
    ./scripts/feeds update wrtafterai_local || fail "本地 wrtafterai_local feed 索引刷新失败"
    ./scripts/feeds install -a || fail "feeds install 失败"
else
    # 网络抖动重试：最多 3 次
    update_ok=0
    for i in 1 2 3; do
        echo "  feeds update 第 $i 次..."
        if ./scripts/feeds update -a; then update_ok=1; break; fi
        echo "  第 $i 次失败，重试..."
    done
    [ "$update_ok" -eq 1 ] || fail "feeds update 失败（已重试 3 次）"
    ./scripts/feeds install -a || fail "feeds install 失败"
fi

# ---------- 3. 配置 ----------
say "步骤 3/7 载入配置并生成 .config"
cp "$HW_ROOT/.config.seed" .config
[ -f "$HW_ROOT/diy-part1.sh" ] && bash "$HW_ROOT/diy-part1.sh"
make defconfig || fail "make defconfig 失败"

# 关键包校验
say "步骤 4/7 关键包存在性校验"
for pkg in wrtafterai-settings tailscale luci-app-tailscale-community wrtafterai-mcp luci-app-wrtafterai-aigw luci-app-wrtafterai-netsched sqm-scripts; do
    grep -q "CONFIG_PACKAGE_${pkg}=y" .config || fail "关键包缺失: $pkg（检查 feeds 与依赖）"
    echo "  ✅ $pkg"
done
# QoS 依赖链（sqm-scripts 的运行时依赖，defconfig 必须保留，否则 net_qos_* preview 会报 supported=false）
for pkg in kmod-sched-cake kmod-ifb; do
    grep -q "CONFIG_PACKAGE_${pkg}=y" .config || fail "QoS 内核依赖缺失: $pkg（sqm-scripts 依赖链异常）"
    echo "  ✅ QoS 依赖 $pkg"
done
# 主题是可选包：配置里声明了就必须被 defconfig 保留（防静默丢弃），
# 没声明则跳过，允许自定义编译改用别的主题甚至不装 WrtAfterAI 主题。
while IFS= read -r pkg; do
    grep -q "CONFIG_PACKAGE_${pkg}=y" .config || fail "配置中声明的主题被 defconfig 丢弃: $pkg（检查 feed 与依赖）"
    echo "  ✅ 可选主题 $pkg"
done < <(grep -oE '^CONFIG_PACKAGE_luci-theme-[a-z0-9-]+=y' "$HW_ROOT/.config.seed" | sed -E 's/^CONFIG_PACKAGE_(.*)=y$/\1/' | sort -u)
# Hub 与 luci-base http.uc 覆盖不是包，而是 files/ 覆盖层内置；缺文件同样必须拦截
for f in usr/share/ucode/luci/http.uc usr/share/ucode/luci/template/wrtafterai/hub.ut usr/share/luci/menu.d/luci-app-wrtafterai.json usr/share/rpcd/acl.d/luci-app-wrtafterai.json www/luci-static/wrtafterai/hub.js www/luci-static/wrtafterai/data/content.json; do
    [ -f "$HW_ROOT/files/$f" ] || fail "files/ 覆盖层文件缺失: files/$f"
    echo "  ✅ files/$f"
done
# 唯一版本源 tools/versions.json：包版本、Skill 包、工具数量、Hub/官网/README 口径一致性
python3 "$HW_ROOT/tools/check-versions.py" --check || fail "版本口径漂移（唯一版本源 tools/versions.json）"
echo "  ✅ 版本口径一致性"

# ---------- 5. ucode 语法预检 ----------
# LuCI 模板在浏览器请求时才由 ucode 编译，编译固件本身发现不了语法错误
# （曾用 JS 的 for...of 与 /m 正则修饰符导致 About 页 500），这里提前拦住。
say "步骤 5/7 ucode 模板/脚本语法预检"
# 加载器通常是符号链接，不能用 -type f
LOADER=$(find "$BUILD_ROOT/staging_dir/toolchain-"* -name "ld-musl-*.so.1" 2>/dev/null | head -1)
ROOTDIR=$(find "$BUILD_ROOT/staging_dir/target-"* -maxdepth 1 -type d -name "root-*" 2>/dev/null | head -1)

# 候选 ucode 需逐个验证：build_dir 里同时存在源码构建产物和 ipkg-x86_64 打包中间产物，
# 后者缺运行库，直接用会误报语法错误。用 -e 'print(1)' 实测挑出能跑的那个。
pick_ucode() {
    local cand
    while IFS= read -r cand; do
        [ -n "$LOADER" ] && [ -n "$ROOTDIR" ] || return 1
        if "$LOADER" --library-path "$ROOTDIR/lib:$ROOTDIR/usr/lib" "$cand" \
            -L "$ROOTDIR/usr/lib/ucode" -L "$ROOTDIR/usr/share/ucode" \
            -e 'print(1)' >/dev/null 2>&1; then
            echo "$cand"
            return 0
        fi
    done < <(find "$BUILD_ROOT/build_dir" -path "*/ucode-*/ucode" -type f -perm -u+x 2>/dev/null)
    return 1
}
UCODE_BIN=$(pick_ucode || true)
if [ -z "$UCODE_BIN" ]; then
    echo "  未找到可运行的 ucode，尝试构建..."
    (cd "$BUILD_ROOT" && make -j"${cpus}" tools/ucode/compile) >/dev/null 2>&1 || true
    UCODE_BIN=$(pick_ucode || true)
fi
if [ -z "$UCODE_BIN" ]; then
    echo "  ⚠️  没有可用的 ucode，跳过预检（首次全量编译可能出现）"
else
    if [ -z "$LOADER" ] || [ -z "$ROOTDIR" ]; then
        echo "  ⚠️  缺少 musl 加载器或目标 rootfs，跳过预检"
    else
        UCODE_RUN=("$LOADER" "--library-path" "$ROOTDIR/lib:$ROOTDIR/usr/lib" "$UCODE_BIN" \
            -L "$ROOTDIR/usr/lib/ucode" -L "$ROOTDIR/usr/share/ucode")
        check_ok=1
        checked=0
        while IFS= read -r f; do
            checked=$((checked + 1))
            # -o /dev/null：语法检查不落 uc.out 到构建树或源码仓库。
            if [[ "$f" == *.ut ]]; then
                "${UCODE_RUN[@]}" -c -T -o /dev/null "$f" >/dev/null 2>&1 || {
                    echo "  ❌ 模板语法错误: $f"
                    "${UCODE_RUN[@]}" -c -T -o /dev/null "$f" 2>&1 | head -20
                    check_ok=0
                }
            else
                # -c 按 raw script 编译；含 export/import 的模块（如 luci/http.uc）会误报
                # 「Exports may only appear at top level of a module」。先按脚本检，
                # 失败再按 -cmodule（loadable library）复核，两者都失败才是真语法错误。
                if "${UCODE_RUN[@]}" -c -o /dev/null "$f" >/dev/null 2>&1 ||
                   "${UCODE_RUN[@]}" -cmodule -o /dev/null "$f" >/dev/null 2>&1; then
                    :
                else
                    echo "  ❌ ucode 语法错误: $f"
                    "${UCODE_RUN[@]}" -c -o /dev/null "$f" 2>&1 | head -20
                    check_ok=0
                fi
            fi
        done < <(find "$HW_ROOT" "$PKG_ROOT" -type f \( -name "*.ut" -o -name "*.uc" \))
        [ "$check_ok" -eq 1 ] || fail "ucode 语法预检未通过"
        echo "  ✅ $checked 个 ucode 文件语法通过"
    fi
fi

# ---------- 6. 构建期修改 ----------
say "步骤 6/7 构建期修改（DIY Part 2 + files）"
[ -f "$HW_ROOT/diy-part2.sh" ] && (cd "$BUILD_ROOT" && bash "$HW_ROOT/diy-part2.sh")
mkdir -p files/etc/config files/etc/uci-defaults files/www/luci-static
[ -d "$HW_ROOT/files" ] && cp -r "$HW_ROOT/files/"* files/
[ "$CLEAN_BUILD" -eq 1 ] && make clean

# ---------- 7. 编译 ----------
say "步骤 7/7 编译固件"
if [ "$SKIP_DOWNLOAD" -eq 0 ]; then
    make download -j8 || fail "源码包下载失败（可重试，dl/ 会缓存）"
fi
make -j"${cpus}" || {
    echo "  并行编译失败，转单线程输出详细日志重试..."
    make -j1 V=s || fail "编译失败，请查看上方日志"
}

# ---------- 产物汇总 ----------
say "编译完成，产物清单"
OUT_DIR="$BUILD_ROOT/bin/targets/x86/64"
[ -d "$OUT_DIR" ] || fail "未找到产物目录 $OUT_DIR"
echo "  固件镜像:"
ls -lh "$OUT_DIR"/*.img* 2>/dev/null | sed 's/^/    /' || echo "    （无镜像）"
echo "  关键 apk 包:"
for pkg in wrtafterai-settings tailscale luci-app-tailscale-community wrtafterai-mcp luci-app-wrtafterai-aigw; do
    found=$(find "$BUILD_ROOT/bin" -name "${pkg}-*.apk" 2>/dev/null | head -1)
    if [ -n "$found" ]; then
        echo "    ✅ $(basename "$found")"
    else
        echo "    ⚠️  未找到 ${pkg}-*.apk"
    fi
done
echo "  主题 apk（可选包，按 .config.seed 声明）:"
while IFS= read -r pkg; do
    found=$(find "$BUILD_ROOT/bin" -name "${pkg}-*.apk" 2>/dev/null | head -1)
    [ -n "$found" ] && echo "    ✅ $(basename "$found")" || echo "    ⚠️  未找到 ${pkg}-*.apk"
done < <(grep -oE '^CONFIG_PACKAGE_luci-theme-[a-z0-9-]+=y' "$HW_ROOT/.config.seed" | sed -E 's/^CONFIG_PACKAGE_(.*)=y$/\1/' | sort -u)
echo
echo "固件目录: $OUT_DIR"
