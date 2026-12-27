#!/bin/sh
# WrtAfterAI 首启数据分区自动配置
# 把系统盘尾部的未分配空间建成一个数据分区，挂到 /mnt/data，
# 并把 Docker data_root 指向它；4G 系统分区只留给基础系统与 apk。
# 幂等依据是可观测状态（已挂载 / 已有标签分区 / 尾部空闲大小），
# 不依赖"怎么刷进来的"：全新整盘写、只写分区、在线升级都不重复动盘。
# 安全：只操作系统盘自身，不碰其他磁盘，只动尾部 Free Space；GPT 备份头错位时仅修复元数据。
set -u

CONF=/etc/config/wrtafterai
STATE_DIR=/etc/wrtafterai
STATE=$STATE_DIR/data-setup.state
LOG=/tmp/wrtafterai-data-setup.log
LABEL=WRTAFTERAI-DATA
MOUNT=/mnt/data
MIN_MB=8192

mkdir -p "$STATE_DIR" 2>/dev/null || exit 0

log() { echo "$(date '+%F %T') $*" >> "$LOG"; logger -t wrtafterai-data "$*"; }

state_set() {
	local kv
	: > "$STATE"
	for kv in "$@"; do echo "$kv" >> "$STATE"; done
}

ensure_section() {
	[ -n "$(uci -q get wrtafterai.data 2>/dev/null)" ] && return 0
	local sec
	# 全新固件不一定预置 /etc/config/wrtafterai；uci add 不会创建缺失的配置包。
	# 先创建空文件，确保成功/失败原因都能写入 UCI，而不是回退成 unknown。
	[ -f "$CONF" ] || : > "$CONF"
	sec=$(uci -q add wrtafterai setup 2>/dev/null) || return 1
	uci -q rename "wrtafterai.$sec=data" >/dev/null 2>&1
}

set_status() { # status reason device fstype size_mb
	ensure_section || return 1
	uci -q set wrtafterai.data.status="$1"
	uci -q set wrtafterai.data.reason="$2"
	uci -q set wrtafterai.data.device="${3:-}"
	uci -q set wrtafterai.data.fstype="${4:-}"
	uci -q set wrtafterai.data.size_mb="${5:-}"
	uci -q commit wrtafterai
	state_set "status=$1" "reason=$2" "device=${3:-}" "fstype=${4:-}" "size_mb=${5:-}"
}

mounted_dev() { awk -v m="$MOUNT" '$2 == m { print $1; exit }' /proc/mounts; }
label_dev()   { blkid -L "$LABEL" 2>/dev/null | head -1; }
fstab_has()   { uci -q show fstab 2>/dev/null | grep -q "\.target='$MOUNT'"; }

# 挂载点/目录的布局收口：数据分区是用户的自由空间，Docker 只占一个子目录。
#  - 同一块分区被挂到多个位置时（热插拔会额外挂到 /mnt/<dev>），只留目标挂载点
#  - 历史配置若把整块分区挂到了 <MOUNT>/docker，摘掉它，让 docker 回到普通子目录
normalize_layout() { # $1=dev
	local dev=$1 bare=$1 mp
	bare=${bare##*/}
	# 热插拔/block 会把分区额外挂到 /mnt/<设备名>，与正式挂载点重复：只保留正式那个。
	# 不碰用户自己建的挂载点，只精确处理 /mnt/<设备名> 与 <MOUNT>/docker 两种已知位置。
	mp="/mnt/$bare"
	if [ "$mp" != "$MOUNT" ] && [ "$(awk -v m="$mp" '$2 == m { print $1; exit }' /proc/mounts)" = "$dev" ]; then
		umount -l "$mp" >/dev/null 2>&1 && log "unmounted duplicate mount $mp (same device $dev)"
	fi
	# 历史配置若把整块分区挂到 <MOUNT>/docker，摘掉它：docker 应该是普通子目录，
	# 顶层空间归用户自由使用。
	if [ "$(awk -v m="$MOUNT/docker" '$2 == m { print $1; exit }' /proc/mounts)" = "$dev" ]; then
		umount -l "$MOUNT/docker" >/dev/null 2>&1 && log "detached legacy mount $MOUNT/docker; it is a plain dir again"
	fi
	mkdir -p "$MOUNT/docker" 2>/dev/null
	chmod 755 "$MOUNT" 2>/dev/null
	rmdir "$MOUNT/wa-secrets" 2>/dev/null
}

find_sysdisk() {
	local mp src d
	# x86 镜像的 /overlay 通常是 loop 设备，PKNAME 为空；必须从真实系统分区反查。
	# /boot、/rom 都位于系统盘，优先级高于 /overlay 与 /。
	for mp in /boot /rom /overlay /; do
		src=$(awk -v m="$mp" '$2 == m { print $1; exit }' /proc/mounts)
		case "$src" in /dev/*) ;; *) continue ;; esac
		# -r 禁用树形前缀，-p 输出完整 /dev 路径；真机默认输出会带 ├─/└─。
		d=$(lsblk -nrpo PKNAME "$src" 2>/dev/null | head -1)
		[ -n "$d" ] || continue
		d=${d#/dev/}
		[ -d "/sys/block/$d" ] || continue
		echo "/dev/$d"
		return 0
	done
	return 1
}

free_tail() { # -> "start_sectors size_sectors"
	parted -s -f "$1" unit s print free 2>/dev/null |
		awk '/Free Space/ { s=$1; z=$3 } END { if (z != "") { gsub(/s$/, "", s); gsub(/s$/, "", z); print s, z } }'
}

# 确保 data 分区挂载并写好 fstab / dockerd 数据目录
attach_data() { # dev
	local dev=$1 uuid fstype sec
	uuid=$(blkid -s UUID -o value "$dev" 2>/dev/null)
	fstype=$(blkid -s TYPE -o value "$dev" 2>/dev/null)
	[ -z "$fstype" ] && fstype=ext4
	mkdir -p "$MOUNT"

	if ! fstab_has; then
		sec=$(uci -q add fstab mount 2>/dev/null) || sec=""
		if [ -n "$sec" ]; then
			uci -q set "fstab.$sec.target=$MOUNT"
			uci -q set "fstab.$sec.device=UUID=$uuid"
			uci -q set "fstab.$sec.fstype=$fstype"
			uci -q set "fstab.$sec.options=rw,noatime"
			uci -q set "fstab.$sec.enabled=1"
			uci -q set "fstab.$sec.enabled_fsck=0"
			uci -q commit fstab
		fi
	fi
	[ -n "$(mounted_dev)" ] || mount -t "$fstype" "$dev" "$MOUNT" >/dev/null 2>&1 || block mount >/dev/null 2>&1
	normalize_layout "$dev"

	# Docker 数据目录必须落在独立分区，4G overlay 只给系统与 apk
	if [ -f /etc/config/dockerd ]; then
		uci -q set dockerd.globals.data_root="$MOUNT/docker"
		uci -q commit dockerd
	fi
	log "attached $dev ($fstype) -> $MOUNT; docker data_root=$MOUNT/docker"
}

main() {
	local dev disk tail start sectors size_mb ptable part_num pdev fstype sec
	# 1) 已挂载：完成
	dev=$(mounted_dev)
	if [ -n "$dev" ]; then
		normalize_layout "$dev"
		set_status ready already_mounted "$dev" "" ""
		log "already mounted: $dev"
		return 0
	fi
	# 2) 已有标签分区（例如从旧版本升级、或用户已手动建过）：只挂载，不格式化
	dev=$(label_dev)
	if [ -n "$dev" ]; then
		attach_data "$dev"
		size_mb=$(lsblk -b -n -o SIZE "$dev" 2>/dev/null | awk '{print int($1/1048576)}')
		set_status ready existing_partition "$dev" "$(blkid -s TYPE -o value "$dev")" "$size_mb"
		log "existing labelled partition reused: $dev"
		return 0
	fi
	# 3) 找系统盘（只此一块，不碰其他磁盘）
	disk=$(find_sysdisk)
	if [ -z "$disk" ] || [ ! -b "$disk" ]; then
		set_status skipped no_system_disk "" "" ""
		log "skip: system disk not found"
		return 0
	fi
	# 4) 找尾部空闲（只动尾部 Free Space）
	tail=$(free_tail "$disk")
	start=$(echo "$tail" | awk '{print $1}')
	sectors=$(echo "$tail" | awk '{print $2}')
	if [ -z "$start" ] || [ -z "$sectors" ]; then
		set_status skipped no_free_space "" "" ""
		log "skip: no trailing free space on $disk"
		return 0
	fi
	size_mb=$(( sectors * 512 / 1048576 ))
	if [ "$size_mb" -lt "$MIN_MB" ]; then
		set_status skipped free_too_small "" "" "$size_mb"
		log "skip: trailing free space ${size_mb}MB < ${MIN_MB}MB on $disk"
		return 0
	fi
	# 5) 建分区（GPT 用分区名，MBR 用 primary）
	ptable=$(parted -s -f "$disk" print 2>/dev/null | awk -F': *' '/Partition Table/{print $2; exit}')
	if [ "$ptable" = "gpt" ]; then
		parted -s -f "$disk" mkpart WRTAFTERAI-DATA f2fs "${start}s" 100% >/dev/null 2>&1
	else
		parted -s -f "$disk" mkpart primary f2fs "${start}s" 100% >/dev/null 2>&1
	fi
	if [ $? -ne 0 ]; then
		set_status failed create_partition "" "" "$size_mb"
		log "FAIL: create partition on $disk from ${start}s"
		return 0
	fi
	partx -a "$disk" >/dev/null 2>&1 || true
	sleep 1
	# 必须使用 raw + full-path：默认 lsblk 会输出 "└─nvme0n1p3"，
	# 拼接成 /dev/└─nvme0n1p3 后 mkfs 必然失败，还会删除刚建好的分区。
	pdev=$(lsblk -nrpo NAME "$disk" 2>/dev/null | tail -1)
	[ -z "$pdev" ] && { set_status failed find_partition "" "" "$size_mb"; log "FAIL: new partition device not found"; return 0; }
	part_num=$(echo "$pdev" | grep -oE '[0-9]+$')
	# 6) 格式化：f2fs 优先，失败回退 ext4；都失败则删除新建分区
	fstype=""
	if command -v mkfs.f2fs >/dev/null 2>&1; then
		mkfs.f2fs -f -l "$LABEL" "$pdev" >/dev/null 2>&1 && fstype=f2fs
	fi
	if [ -z "$fstype" ] && command -v mkfs.ext4 >/dev/null 2>&1; then
		mkfs.ext4 -F -L "$LABEL" "$pdev" >/dev/null 2>&1 && fstype=ext4
	fi
	if [ -z "$fstype" ]; then
		[ -n "$part_num" ] && parted -s -f "$disk" rm "$part_num" >/dev/null 2>&1
		set_status failed format_partition "" "" "$size_mb"
		log "FAIL: format $pdev; partition removed"
		return 0
	fi
	# 7) 挂载 + fstab + dockerd data_root
	attach_data "$pdev"
	set_status ready auto_created "$pdev" "$fstype" "$size_mb"
	log "OK: created $pdev ($fstype, ${size_mb}MB) -> $MOUNT"
	return 0
}

main
exit 0
