#!/bin/sh
# WrtAfterAI LAN DNS 权威域守卫（幂等，每次开机执行）
#
# 本机 dnsmasq 的真实解析层次（对应本固件 dnsmasq.init 的实现）：
#   1. hosts 层：/etc/hosts、/tmp/hosts/*（--addn-hosts）
#      注意 dhcp_domain_add() 把 config domain 直接写进 hosts 文件，
#      不是 --address=，所以它是普通 A 记录，不做通配，也不会走上游。
#   2. DHCP 租约名（/tmp/dhcp.leases），租约生效后才注册
#   3. config cname
#   4. local=/域/ 权威域：域内未命中返回 NXDOMAIN，不转发
#   5. 其余转发 server=127.0.0.1#7874（OpenClash，noresolv=1）
#
# 只做三件事，不修改 server，不触碰 OpenClash：
#   - LAN 域 afterai，并把 /lan/、/afterai/ 合并成一个 local 值
#   - 用 config domain 写一台路由器自己的名字 wrt（裸名，expandhosts 会同时
#     给出 wrt 与 wrt.afterai；MCP 默认地址 http://wrt.afterai:8443/mcp 依赖它）
#   - 保证 expandhosts=1，否则裸名拿不到 .afterai 别名
#
# 服务名不在这里注册：AI 网关的主机名由 aigw-helper.sh 自己写（用户可改）。

set -u

CHANGED=0

LAN_IP=$(uci -q get network.lan.ipaddr 2>/dev/null | cut -d/ -f1)
[ -n "$LAN_IP" ] || LAN_IP=192.168.31.100

# 1) LAN 域
if [ "$(uci -q get dhcp.@dnsmasq[0].domain 2>/dev/null)" != "afterai" ]; then
	uci -q set dhcp.@dnsmasq[0].domain='afterai' && CHANGED=1
fi

# 2) expandhosts：裸名同时注册 <name> 与 <name>.afterai
if [ "$(uci -q get dhcp.@dnsmasq[0].expandhosts 2>/dev/null)" != "1" ]; then
	uci -q set dhcp.@dnsmasq[0].expandhosts='1' && CHANGED=1
fi

# 3) local=/域/ 必须是单个值
#    dnsmasq.init 的 append_parm 只读一个 option 值；若 local 是 list，会生成
#    "local=/lan/ /afterai/"，dnsmasq 直接报错拒绝启动（整台设备 DNS 全挂），
#    而不是忽略。LuCI 自己的「Resolve these locally」也是单个值：
#    占位符 /internal.example.com/private.example.com/example.org
#    这里统一合并成 "local=/lan/afterai/"。
merge_local() {
	local cur have out d
	cur=$(uci -q get dhcp.@dnsmasq[0].local 2>/dev/null | tr ' ' '/')
	have=""
	for d in $(echo "$cur" | tr '/' ' '); do
		case " $have " in *" $d "*) ;; *) have="$have $d" ;; esac
	done
	for d in lan afterai; do
		case " $have " in *" $d "*) ;; *) have="$have $d" ;; esac
	done
	out=""
	for d in $have; do out="$out/$d"; done
	out="$out/"
	[ "$out" = "$(uci -q get dhcp.@dnsmasq[0].local 2>/dev/null)" ] && return 1
	uci -q set "dhcp.@dnsmasq[0].local=$out"
}
merge_local && CHANGED=1

# 4) 路由器自己的名字：落在 hosts 层，写裸名
#    同名记录已存在时校正 IP —— 改过 LAN 网段后不会残留旧地址。
ensure_record() { # $1=名字 $2=IP
	local sec hit=""
	for sec in $(uci -q show dhcp 2>/dev/null | sed -n 's/^dhcp\.\([^.=]*\)=domain$/\1/p'); do
		[ "$(uci -q get "dhcp.$sec.name" 2>/dev/null)" = "$1" ] || continue
		hit=1
		[ "$(uci -q get "dhcp.$sec.ip" 2>/dev/null)" = "$2" ] || {
			uci -q set "dhcp.$sec.ip=$2" && CHANGED=1
		}
	done
	[ -n "$hit" ] && return 0
	sec=$(uci -q add dhcp domain 2>/dev/null) || return 1
	[ -n "$sec" ] || return 1
	uci -q set "dhcp.$sec.name=$1"
	uci -q set "dhcp.$sec.ip=$2"
	CHANGED=1
}

ensure_record "wrt" "$LAN_IP"

[ "$CHANGED" = 1 ] || exit 0

uci -q commit dhcp || exit 1
/etc/init.d/dnsmasq reload >/dev/null 2>&1 || /etc/init.d/dnsmasq restart >/dev/null 2>&1
logger -t wrtafterai-dns "LAN domain=afterai local=$(uci -q get dhcp.@dnsmasq[0].local), record wrt -> $LAN_IP"
exit 0
