#!/usr/bin/env python3
"""单一版本源校验 / 同步（tools/versions.json）。

用法：
  python3 tools/check-versions.py --check   # 只读：列出所有漂移，退出码 1 表示有漂移
  python3 tools/check-versions.py --sync    # 生成运行期版本文件 + 改写机械可推导的版本点
  python3 tools/check-versions.py          # 同 --check

设计：静态构建文件无法在浏览器里 fetch JSON，因此由本脚本在构建前生成/改写；
运行期（Hub JS）直接 fetch data/versions.json。两者共用同一份 versions.json。
"""
import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent          # wrtafterai 仓
PKG = ROOT.parent / "wrtafterai-package"              # 插件仓
GH = ROOT.parent.parent / "gh-pages-wt"                # 官网 gh-pages 工作树
SRC = ROOT / "tools" / "versions.json"
HUB_DATA = ROOT / "files/www/luci-static/wrtafterai/data"
VIEW_DIR = PKG / "luci-app-wrtafterai-netsched/htdocs/luci-static/resources/view/wrtafterai"

problems = []
synced = []
CI_ONLY = False   # CI 只 checkout 固件仓，跳过插件仓与 gh-pages 工作树的文件


def in_scope(p):
    if not CI_ONLY:
        return True
    # 必须用路径归属判断：同级目录 wrtafterai-package 的字符串前缀
    # 恰好以固件仓名 wrtafterai 开头，前缀比较会把它误判为仓内文件。
    try:
        Path(p).resolve().relative_to(ROOT.resolve())
        return True
    except ValueError:
        return False


def read(p):
    return Path(p).read_text(encoding="utf-8")


def write(p, s):
    p = Path(p)
    if not p.exists() or p.read_text(encoding="utf-8") != s:
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(s, encoding="utf-8")
        synced.append(str(p))


def must(p, *needles):
    """文件必须包含每个字面串；缺一即漂移。"""
    if not in_scope(p):
        return
    try:
        s = read(p)
    except OSError as e:
        problems.append("文件不可读 %s (%s)" % (p, e))
        return
    for n in needles:
        if n not in s:
            problems.append("缺少 %r → %s" % (n, p))


def stale(p, *patterns):
    """文件不得命中过期版本正则（带数字边界，避免 0.1.10 被 0.1.1 误判）。

    跳过以「- YYYY-」开头的历史变更记录：那里记的是当时发布过的旧版本，属事实而非漂移。
    """
    if not in_scope(p):
        return
    try:
        lines = read(p).splitlines()
    except OSError:
        return
    body = "\n".join(l for l in lines if not re.match(r"^\s*-\s*20\d\d-", l))
    for pat in patterns:
        if re.search(pat, body):
            problems.append("残留过期口径 /%s/ → %s" % (pat, p))


def derive(v):
    ns = v["packages"]["luci-app-wrtafterai-netsched"]
    mcp = v["packages"]["wrtafterai-mcp"]
    sk = v["skill"]["version"]
    t = v["tools"]
    return {
        "ns": ns,
        "mcp": mcp,
        "skill": sk,
        "skill_zip": v["skill"]["file"],
        "view": "netsched_v%s.js" % ns.replace(".", "_"),
        "menu": "wrtafterai/netsched_v%s" % ns.replace(".", "_"),
        "counts": "%d 个工具（%d 只读 / %d 受控写）" % (t["total"], t["readonly"], t["write"]),
        "mcp_badge": "MCP %d" % t["total"],
        "tools_tag": "%d tools" % t["total"],
        "skill_md": "共 **%d 个工具**：%d 个只读" % (t["total"], t["readonly"]),
        "skill_header": "当前提供 **%d 个工具：%d 个只读 + %d 个受控写**" % (t["total"], t["readonly"], t["write"]),
        "zip_url": "/luci-static/wrtafterai/skill/" + v["skill"]["file"],
        "quarter": v["quarter"],
    }


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def zip_targets(v):
    """Skill zip 的两个投放点：固件 LuCI 静态目录 + 官网静态目录。"""
    name = v["skill"]["file"]
    return [
        ROOT / "files/www/luci-static/wrtafterai/skill" / name,
        GH / "luci-static/wrtafterai/skill" / name,
    ]


def check(v):
    d = derive(v)
    ns_old = r"(?<![\d.])0\.1\.[0-9](?![\d])"   # 0.1.0~0.1.9 单数字小版本
    # --- 机械可推导的版本链 ---
    must(PKG / "luci-app-wrtafterai-netsched/Makefile", "PKG_VERSION:=%s" % d["ns"])
    must(PKG / "luci-app-wrtafterai-netsched/root/usr/share/luci/menu.d/luci-app-wrtafterai-netsched.json", '"%s"' % d["menu"])
    must(PKG / "wrtafterai-mcp/internal/netsched/config.go", 'Version = "%s"' % d["ns"])
    must(PKG / "wrtafterai-mcp/Makefile", "PKG_VERSION:=%s" % d["mcp"])
    must(PKG / "luci-app-wrtafterai-aigw/Makefile", "PKG_VERSION:=%s" % v["packages"]["luci-app-wrtafterai-aigw"])
    must(PKG / "luci-theme-wrtafterai/Makefile", "PKG_VERSION:=%s" % v["packages"]["luci-theme-wrtafterai"])
    # CI 只 checkout 固件仓，插件仓文件不在作用域内；sha256 校验随之跳过
    manifest_path = PKG / "wrtafterai-mcp/skill/manifest.json"
    manifest = json.loads(read(manifest_path)) if in_scope(manifest_path) else {}
    must(PKG / "wrtafterai-mcp/skill/manifest.json", '"version": "%s"' % sk_safe(v), '"file": "%s"' % d["skill_zip"])
    must(PKG / "wrtafterai-mcp/skill/build.sh", '${1:-%s}' % d["skill"])
    # Skill zip 单一源在插件仓；固件与官网两处静态副本必须存在且与 manifest sha256 一致
    src_zip = PKG / "wrtafterai-mcp/skill" / d["skill_zip"]
    expect_sha = manifest.get("sha256")
    if in_scope(src_zip) and src_zip.exists() and expect_sha:
        if sha256_file(src_zip) != expect_sha:
            problems.append("插件仓 Skill zip 与 manifest sha256 不一致 %s" % src_zip)
    for p in zip_targets(v):
        if not in_scope(p):
            continue
        if not p.exists():
            problems.append("Skill zip 缺失（下载会 404）→ %s" % p)
        elif expect_sha and sha256_file(p) != expect_sha:
            problems.append("Skill zip sha256 与 manifest 不一致 → %s" % p)
    if in_scope(VIEW_DIR / d["view"]) and not (VIEW_DIR / d["view"]).exists():
        problems.append("视图文件缺失 %s" % (VIEW_DIR / d["view"]))
    for f in (sorted(VIEW_DIR.glob("netsched_v*.js")) if in_scope(VIEW_DIR) else []):
        if f.name != d["view"]:
            problems.append("残留旧视图文件 %s" % f.name)
    # --- 运行期数据（Hub / 官网同源）---
    for p in (HUB_DATA / "versions.json", GH / "data/versions.json"):
        if not in_scope(p):
            continue
        try:
            if json.loads(read(p)) != v:
                problems.append("运行期版本源与唯一源不一致 %s" % p)
        except (OSError, ValueError) as e:
            problems.append("运行期版本源缺失或非法 %s (%s)" % (p, e))
    # --- 文档 / Hub 内容口径 ---
    must(ROOT / "README.md", d["counts"])
    must(PKG / "README.md", "| `luci-app-wrtafterai-netsched` | %s |" % d["ns"], "| `wrtafterai-mcp` | %s |" % d["mcp"])
    must(PKG / "wrtafterai-mcp/README.md", d["skill_zip"])
    must(GH / "docs/03-features.md", "| `luci-app-wrtafterai-netsched` | %s |" % d["ns"], d["counts"])
    must(GH / "docs/08-network-scheduler.md", "`luci-app-wrtafterai-netsched` %s" % d["ns"])
    must(GH / "docs/07-mcp-skill.md", "工具共 **%d 个**：%d 个只读查询，%d 个受控写操作" % (v["tools"]["total"], v["tools"]["readonly"], v["tools"]["write"]), d["skill_zip"])
    must(GH / "docs/01-overview.md", d["counts"])
    must(GH / "data/features.json", "MCP %d 工具（%d 只读 / %d 受控写）" % (v["tools"]["total"], v["tools"]["readonly"], v["tools"]["write"]))
    must(GH / "data/tools.json", '"version": "%s"' % d["mcp"], d["zip_url"], d["tools_tag"])
    must(GH / "data/content.json", '"%s"' % d["mcp_badge"])
    must(GH / "index.html", '<span class="v" id="siteQuarter">%s</span>' % d["quarter"],
         "'siteQuarter2'", "./data/versions.json")
    must(PKG / "wrtafterai-mcp/skill/src/SKILL.md", d["skill_header"])
    must(PKG / "wrtafterai-mcp/skill/src/references/tools.md", d["skill_md"])
    # 过期版本口径不得出现在「当前版本」类文件（历史 changelog 不在此列）
    for p in [ROOT / "README.md", PKG / "README.md", GH / "docs/03-features.md",
              GH / "docs/08-network-scheduler.md", GH / "docs/README.md",
              GH / "data/tools.json", HUB_DATA / "tools.json"]:
        stale(p, ns_old)


def sk_safe(v):
    return v["skill"]["version"]


def sync(v):
    d = derive(v)
    # 包 Makefile
    pairs = [
        (PKG / "luci-app-wrtafterai-netsched/Makefile", "PKG_VERSION:=", d["ns"]),
        (PKG / "wrtafterai-mcp/Makefile", "PKG_VERSION:=", d["mcp"]),
        (PKG / "luci-app-wrtafterai-aigw/Makefile", "PKG_VERSION:=", v["packages"]["luci-app-wrtafterai-aigw"]),
        (PKG / "luci-theme-wrtafterai/Makefile", "PKG_VERSION:=", v["packages"]["luci-theme-wrtafterai"]),
    ]
    for p, key, val in pairs:
        s = read(p)
        write(p, re.sub(r"(?m)^PKG_VERSION:=.*$", "PKG_VERSION:=%s" % val, s, count=1))
    # config.go / menu.d / skill manifest / build.sh
    p = PKG / "wrtafterai-mcp/internal/netsched/config.go"
    write(p, re.sub(r'Version = "[^"]+"', 'Version = "%s"' % d["ns"], read(p), count=1))
    p = PKG / "luci-app-wrtafterai-netsched/root/usr/share/luci/menu.d/luci-app-wrtafterai-netsched.json"
    write(p, re.sub(r'"path":\s*"wrtafterai/netsched_v[0-9_]+"', '"path": "%s"' % d["menu"], read(p), count=1))
    p = PKG / "wrtafterai-mcp/skill/manifest.json"
    s = re.sub(r'"version":\s*"[^"]+"', '"version": "%s"' % d["skill"], read(p), count=1)
    s = re.sub(r'"file":\s*"[^"]+"', '"file": "%s"' % d["skill_zip"], s, count=1)
    write(p, s)
    p = PKG / "wrtafterai-mcp/skill/build.sh"
    s = re.sub(r'VERSION="\$\{1:-[^}]+\}"', 'VERSION="${1:-%s}"' % d["skill"], read(p))
    write(p, re.sub(r'默认 [0-9.]+', '默认 %s' % d["skill"], s))
    # 视图文件改名（浏览器缓存既有手段）
    for f in (sorted(VIEW_DIR.glob("netsched_v*.js")) if in_scope(VIEW_DIR) else []):
        if f.name != d["view"]:
            (VIEW_DIR / d["view"]).write_text(f.read_text(encoding="utf-8"), encoding="utf-8")
            f.unlink()
            synced.append("rename %s → %s" % (f.name, d["view"]))
    # 运行期版本源：固件内 + 官网
    for p in (HUB_DATA / "versions.json", GH / "data/versions.json"):
        write(p, json.dumps(v, ensure_ascii=False, indent=2) + "\n")
    # Hub 数据文件里机械可推导的字段
    for base in (HUB_DATA, GH / "data"):
        p = base / "tools.json"
        obj = json.loads(read(p))
        for it in obj.get("items", []):
            if it.get("id") == "wrtafterai-mcp":
                it["version"] = d["mcp"]
                it["description"] = ("提供 %d 个工具：%d 个只读查询与 %d 个受控写操作。写操作统一经过干跑预览、"
                                      "change_id 二次确认、配置备份与审计；网络调度域含 %d 个工具（4 只读诊断 + 3 QoS 调控）。"
                                      % (v["tools"]["total"], v["tools"]["readonly"], v["tools"]["write"], v["tools"]["netsched"]))
                it["tags"] = ["MCP", "Agent", d["tools_tag"]]
            if it.get("id") == "wrtafterai-router-skill":
                it["version"] = d["skill"]
                it["url"] = d["zip_url"]
        # 网络调度在 Hub「AI 工具」页有独立条目；版本、描述与标签都从唯一版本源刷新，
        # 已存在时也要更新措辞，否则 V0.1 的旧描述会一直留在运行期数据里。
        ns_entry = {
            "id": "luci-app-wrtafterai-netsched",
            "kind": "plugin",
            "title": "网络调度",
            "summary": "固件内置的可视化流量面板与全链路回溯审计，配套 AI 诊断与 QoS 调控工具。",
            "description": "动态流向图看当前流量从哪台设备、经哪条路径到哪个出口；回溯审计按设备、时间、域名、路径等条件查访问了什么。V0.2 支持受控 QoS 带宽调控（干跑 + 确认 + 备份 + 回滚），仅作用于真实 WAN 出口；日志只存本地。",
            "version": d["ns"],
            "status": "内置",
            "source": "WrtAfterAI",
            "source_url": "https://github.com/gitHardie/wrtafterai-package",
            "url": "/cgi-bin/luci/admin/network/netsched",
            "action": "打开面板",
            "tags": ["LuCI", "V0.2"]
        }
        ns_idx = next((i for i, x in enumerate(obj["items"])
                       if x.get("id") == "luci-app-wrtafterai-netsched"), -1)
        if ns_idx >= 0:
            obj["items"][ns_idx].update(ns_entry)
        else:
            obj["items"].append(ns_entry)
        write(p, json.dumps(obj, ensure_ascii=False, indent="\t") + "\n")
        p = base / "content.json"
        obj = json.loads(read(p))
        bd = obj.get("badges", [])
        for i, b in enumerate(bd):
            if str(b).startswith("MCP "):
                bd[i] = d["mcp_badge"]
        write(p, json.dumps(obj, ensure_ascii=False, indent="\t") + "\n")
        p = base / "features.json"
        obj = json.loads(read(p))
        for it in obj.get("items", []):
            if it.get("category") == "AI 控制面":
                it["desc"] = ("MCP %d 工具（%d 只读 / %d 受控写），只读与读写分级；写操作干跑、二次确认、自动备份、全程审计。"
                              % (v["tools"]["total"], v["tools"]["readonly"], v["tools"]["write"]))
        write(p, json.dumps(obj, ensure_ascii=False, indent="\t") + "\n")
    # Skill zip 从插件仓单一源复制到固件与官网两处静态目录，消除下载 404。
    # 旧版本 zip 一并清理，避免静态目录里堆积历史包。
    src_zip = PKG / "wrtafterai-mcp/skill" / d["skill_zip"]
    if src_zip.exists():
        for p in zip_targets(v):
            p.parent.mkdir(parents=True, exist_ok=True)
            if not p.exists() or sha256_file(p) != sha256_file(src_zip):
                shutil.copy2(src_zip, p)
                synced.append("copy Skill zip → %s" % p)
        for base in (ROOT / "files/www/luci-static/wrtafterai/skill",
                     GH / "luci-static/wrtafterai/skill"):
            for old in base.glob("wrtafterai-mcp-skill-*.zip"):
                if old.name != d["skill_zip"]:
                    old.unlink()
                    synced.append("remove stale %s" % old)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--sync", action="store_true")
    ap.add_argument("--ci", action="store_true", help="只校验固件仓内文件（CI 只 checkout 本仓）")
    a = ap.parse_args()
    global CI_ONLY
    CI_ONLY = a.ci
    v = json.loads(read(SRC))
    if a.sync:
        sync(v)
        print("SYNCED (%d):" % len(synced))
        for p in synced:
            print("  " + p)
    check(v)
    if problems:
        print("VERSION_DRIFT (%d):" % len(problems))
        for p in problems:
            print("  " + p)
        return 1
    print("VERSION_CHECK_OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
