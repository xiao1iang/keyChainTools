#!/usr/bin/env bash
#
# verify-roothide-build.sh
#
# 一键验证 keyChainTools 的 RootHide 修复是否真正生效。
#
# 验证的事实（对应两个并行 worker 的改动合并之后）：
#   a. 主可执行文件不再链接 @loader_path/.jbroot/usr/lib/libroothide.dylib
#      （App 被安装到普通 App 容器、不在 jbroot 内，这个硬链接就是启动崩溃的根因）。
#   b. 主可执行文件定义了 jbroot / rootfs / jbrand 符号（由 RoothideCompat 提供），
#      且不是未定义符号。
#   c. 主可执行文件真正签入了 RootHide 需要的 entitlements：
#        platform-application
#        com.apple.private.security.no-sandbox
#        com.apple.private.security.storage.AppBundles
#        com.apple.private.security.storage.AppDataContainers
#   d. Debug 配置额外签入 get-task-allow。
#   e. pbxproj 的 app target 不再带 "-lroothide" 构建设置。
#   f. keyChainTools/Supporting/RoothideCompat.m 存在，且没有直接 #include/#import <roothide.h>。
#
# 用法：
#   bash Scripts/verify-roothide-build.sh                    # 验证 Debug + Release (iphoneos) + 模拟器 Debug
#   bash Scripts/verify-roothide-build.sh CONFIGURATION=Debug # 只验证 Debug (iphoneos) + 模拟器 Debug
#   bash Scripts/verify-roothide-build.sh CONFIGURATION=Release # 只验证 Release (iphoneos)
#
# 说明：
#   * 构建统一使用 -derivedDataPath build/VerifyDD，不污染全局 DerivedData。
#   * 设备构建关闭 Xcode 代码签名（CODE_SIGNING_ALLOWED=NO），改由工程里的
#     Scripts/ldid-sign.sh 用 ldid 签名并注入 entitlements；这与真机安装流程一致。
#   * 额外传 ENABLE_DEBUG_DYLIB=NO：Debug 默认会把真实代码拆到
#     keyChainTools.debug.dylib，导致“主可执行文件”只剩下一个不会链接 jbroot 的壳，
#     检查会失去意义。关闭该拆分后，主可执行文件就是包含全部代码的真实镜像
#     （与 Release 出货形态一致），otool/nm/entitlements 检查才有意义。
#   * 本脚本只做验证，不修改 App 源码、工程文件或 entitlements。
#     在尚未合并并行改动的分支上它会失败，这是预期结果，应如实报告。
#
set -uo pipefail
export LC_ALL=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." >/dev/null 2>&1 && pwd)"
cd "$ROOT_DIR" || { echo "FAIL: 无法进入仓库根目录"; exit 2; }

# ----------------------------- 参数 -----------------------------
CONFIGURATION_FILTER=""
for arg in "$@"; do
  case "$arg" in
    CONFIGURATION=*) CONFIGURATION_FILTER="${arg#CONFIGURATION=}";;
    Debug|Release)   CONFIGURATION_FILTER="$arg";;
    -h|--help)
      sed -n '2,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0;;
    *) echo "WARN: 忽略未知参数: $arg";;
  esac
done

case "$CONFIGURATION_FILTER" in
  "")        DEVICE_CONFIGS=(Debug Release); RUN_SIM=1;;
  Debug)     DEVICE_CONFIGS=(Debug);         RUN_SIM=1;;
  Release)   DEVICE_CONFIGS=(Release);       RUN_SIM=0;;
  *) echo "FAIL: 无效的 CONFIGURATION '${CONFIGURATION_FILTER}'（仅支持 Debug 或 Release）"; exit 2;;
esac

# ----------------------------- 常量 -----------------------------
DD_PATH="build/VerifyDD"
PROJECT="keyChainTools.xcodeproj"
PBXPROJ="$PROJECT/project.pbxproj"
SCHEME="keyChainTools"
JBROOT_DYLIB="@loader_path/.jbroot/usr/lib/libroothide.dylib"
ROOTHIDECOMPAT_M="keyChainTools/Supporting/RoothideCompat.m"

ENT_KEYS_REQUIRED=(
  "platform-application"
  "com.apple.private.security.no-sandbox"
  "com.apple.private.security.storage.AppBundles"
  "com.apple.private.security.storage.AppDataContainers"
)

# ----------------------------- 工具解析 -----------------------------
# 优先使用 Xcode toolchain（xcrun），其次 /usr/bin，最后 PATH。
# 避免误用 MacPorts/Homebrew 的 GNU otool/nm。
resolve_tool() {
  local name="$1" p
  if command -v xcrun >/dev/null 2>&1; then
    p="$(xcrun --find "$name" 2>/dev/null)"
    if [ -n "$p" ] && [ -x "$p" ]; then printf '%s\n' "$p"; return 0; fi
  fi
  if [ -x "/usr/bin/$name" ]; then printf '%s\n' "/usr/bin/$name"; return 0; fi
  command -v "$name" 2>/dev/null
}

OTOOL="$(resolve_tool otool)"
NM="$(resolve_tool nm)"
CODESIGN="$(resolve_tool codesign)"
FILE_TOOL="$(resolve_tool file)"
PLUTIL="$(resolve_tool plutil)"
LDID="$(command -v ldid 2>/dev/null || true)"

for pair in "otool:$OTOOL" "nm:$NM" "codesign:$CODESIGN"; do
  t="${pair%%:*}"; p="${pair#*:}"
  if [ -z "$p" ] || [ ! -x "$p" ]; then
    echo "FAIL: 找不到必需工具 '$t'，请安装 Xcode 命令行工具。"
    exit 2
  fi
done

# ----------------------------- 计数与输出 -----------------------------
PASS=0
FAIL=0
FAILED_CHECKS=()
pass() { printf 'PASS: %s\n' "$1"; PASS=$((PASS+1)); }
fail() { printf 'FAIL: %s\n' "$1"; FAIL=$((FAIL+1)); FAILED_CHECKS+=("$1"); }
info() { printf 'INFO: %s\n' "$1"; }

# ----------------------------- 构建 -----------------------------
build_config() {
  local config="$1" sdk="$2" destination="$3"
  local logf="$DD_PATH/xcodebuild-${config}-${sdk}.log"
  mkdir -p "$DD_PATH"
  info "构建 ${config} (${sdk})，日志：$logf"
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$config" \
    -sdk "$sdk" \
    -destination "$destination" \
    -derivedDataPath "$DD_PATH" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    ENABLE_DEBUG_DYLIB=NO \
    build >"$logf" 2>&1
}

# ----------------------------- 定位产物 -----------------------------
locate_app() { # $1=config $2=sdk
  local dir="$DD_PATH/Build/Products/${1}-${2}"
  local app
  app="$(/bin/ls -d "$dir"/*.app 2>/dev/null | head -n 1)"
  printf '%s\n' "$app"
}

exe_name_of() { # $1=app
  local app="$1" name
  name="$("$PLUTIL" -extract CFBundleExecutable raw -o - "$app/Info.plist" 2>/dev/null)"
  [ -n "$name" ] || name="keyChainTools"
  printf '%s\n' "$name"
}

# 汇总 entitlements：codesign 优先，ldid 作为回退，两者输出合并。
dump_entitlements() { # $1=exe
  local exe="$1"
  { "$CODESIGN" -d --entitlements :- "$exe" 2>/dev/null
    if [ -n "${LDID:-}" ]; then "$LDID" -e "$exe" 2>/dev/null; fi
  }
}

# 列出可执行文件“已定义”的外部符号名（逐行一个）。
defined_symbols() { # $1=exe
  "$NM" -g "$1" 2>/dev/null | awk 'NF>=2 { t=$(NF-1); n=$NF; if (t != "U") print n }'
}

# 扫描 .app 内所有 Mach-O（主可执行文件之外），看是否仍硬链接 jbroot 库。
scan_bundle_for_jbroot() { # $1=app $2=main_exe
  local app="$1" main_exe="$2" f
  while IFS= read -r f; do
    [ "$f" = "$main_exe" ] && continue
    [ -f "$f" ] || continue
    case "$("$FILE_TOOL" -b "$f" 2>/dev/null)" in
      *Mach-O*)
        if "$OTOOL" -L "$f" 2>/dev/null | grep -Fq "$JBROOT_DYLIB"; then
          printf '%s\n' "$f"
        fi
        ;;
    esac
  done < <(find "$app" -type f 2>/dev/null)
}

# ----------------------------- 单项检查 -----------------------------
check_no_jbroot_link() { # $1=tag $2=app $3=exe
  local tag="$1" app="$2" exe="$3" bad=""
  if "$OTOOL" -L "$exe" 2>/dev/null | grep -Fq "$JBROOT_DYLIB"; then
    bad="$exe"
  fi
  local extra
  extra="$(scan_bundle_for_jbroot "$app" "$exe")"
  [ -n "$extra" ] && bad="${bad:+$bad, }$extra"

  if [ -n "$bad" ]; then
    fail "$tag [a] 仍链接 $JBROOT_DYLIB：$bad"
  else
    pass "$tag [a] 主可执行文件未链接 $JBROOT_DYLIB"
  fi
}

check_symbols() { # $1=tag $2=exe
  local tag="$1" exe="$2" tok missing="" found=""
  local defined
  defined="$(defined_symbols "$exe")"
  for tok in jbroot rootfs jbrand rh_compat_backend; do
    if printf '%s\n' "$defined" | grep -q "$tok"; then
      found="$found $(printf '%s\n' "$defined" | grep "$tok" | tr '\n' ' ')"
    else
      missing="$missing $tok"
    fi
  done
  if [ -z "$missing" ]; then
    pass "$tag [b] 定义了 jbroot/rootfs/jbrand 符号"
    info "$tag [b] 命中定义符号：$found"
  else
    fail "$tag [b] 缺少已定义符号：$missing（若为 Release，可能是链接器 dead-strip 了未被引用的符号，需确保兼容层符号被实际引用或标记 __attribute__((used))）"
  fi
}

check_entitlements() { # $1=tag $2=exe $3=is_debug(0/1)
  local tag="$1" exe="$2" is_debug="$3"
  local ent missing="" key
  ent="$(dump_entitlements "$exe")"
  if [ -z "$ent" ]; then
    fail "$tag [c] 主可执行文件没有可读取的 entitlements（可能未签名）"
  else
    for key in "${ENT_KEYS_REQUIRED[@]}"; do
      printf '%s' "$ent" | grep -Fq "$key" || missing="$missing $key"
    done
    if [ -z "$missing" ]; then
      pass "$tag [c] entitlements 含全部必需键"
    else
      fail "$tag [c] entitlements 缺少：$missing"
    fi
  fi

  if [ "$is_debug" = "1" ]; then
    if printf '%s' "$ent" | grep -Fq "get-task-allow"; then
      pass "$tag [d] Debug entitlements 含 get-task-allow"
    else
      fail "$tag [d] Debug entitlements 缺少 get-task-allow"
    fi
  fi
}

# ----------------------------- 配置级验证 -----------------------------
verify_config() { # $1=config $2=sdk $3=destination
  local config="$1" sdk="$2" destination="$3"
  local tag="$config/$sdk"

  if ! build_config "$config" "$sdk" "$destination"; then
    fail "$tag 构建失败（见 $DD_PATH/xcodebuild-${config}-${sdk}.log）"
    return
  fi
  pass "$tag 构建成功"

  local app exe
  app="$(locate_app "$config" "$sdk")"
  if [ -z "$app" ] || [ ! -d "$app" ]; then
    fail "$tag 未找到构建产物 .app（$DD_PATH/Build/Products/${config}-${sdk}）"
    return
  fi
  exe="$app/$(exe_name_of "$app")"
  if [ ! -f "$exe" ]; then
    fail "$tag 未找到主可执行文件：$exe"
    return
  fi
  info "$tag app=$app"
  info "$tag exe=$exe"

  # 模拟器与设备都要检查“不再硬链接 jbroot 库”。
  check_no_jbroot_link "$tag" "$app" "$exe"

  if [ "$sdk" = "iphoneos" ]; then
    # 符号与 entitlements 只在设备构建上校验：
    # 模拟器构建因 [sdk=iphoneos*] 守卫走的是 roothide stub，不保证导出
    # 外部 jbroot/rootfs/jbrand 符号，也不适用设备签名/entitlements。
    check_symbols "$tag" "$exe"
    local is_debug=0
    [ "$config" = "Debug" ] && is_debug=1
    check_entitlements "$tag" "$exe" "$is_debug"
  else
    info "$tag 模拟器构建仅校验可构建与无 jbroot 硬链接（不校验符号/签名）"
  fi
}

# ----------------------------- 全局（非配置）检查 -----------------------------
check_pbxproj_ldflags() {
  # pbxproj 中出现 -lroothide 即为构建配置行；注释行（// 开头）忽略。
  local hits
  hits="$(grep -n -- '-lroothide' "$PBXPROJ" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*//')"
  if [ -n "$hits" ]; then
    fail "[e] pbxproj 仍存在 -lroothide 构建设置："
    printf '%s\n' "$hits" | sed 's/^/      /'
  else
    pass "[e] pbxproj app target 无 -lroothide 构建设置"
  fi
}

check_roothidecompat_source() {
  if [ ! -f "$ROOTHIDECOMPAT_M" ]; then
    fail "[f] 找不到 $ROOTHIDECOMPAT_M"
    return
  fi
  local hits
  hits="$(grep -nE '#[[:space:]]*(include|import)[[:space:]]*[<"]roothide\.h[>"]' "$ROOTHIDECOMPAT_M" 2>/dev/null)"
  if [ -n "$hits" ]; then
    fail "[f] $ROOTHIDECOMPAT_M 仍直接 include/import <roothide.h>："
    printf '%s\n' "$hits" | sed 's/^/      /'
  else
    pass "[f] $ROOTHIDECOMPAT_M 存在且未直接 include/import <roothide.h>"
  fi
}

# ----------------------------- 主流程 -----------------------------
echo "================================================================"
echo " RootHide 构建验证 — 仓库：$ROOT_DIR"
echo " 配置：${DEVICE_CONFIGS[*]} (iphoneos)$([ "$RUN_SIM" = "1" ] && echo " + 模拟器 Debug")"
echo " DerivedData：$DD_PATH"
echo "================================================================"
echo

for cfg in "${DEVICE_CONFIGS[@]}"; do
  echo "----------------------------------------------------------------"
  echo ">>> 设备配置：$cfg (iphoneos)"
  echo "----------------------------------------------------------------"
  verify_config "$cfg" "iphoneos" "generic/platform=iOS"
  echo
done

if [ "$RUN_SIM" = "1" ]; then
  echo "----------------------------------------------------------------"
  echo ">>> 模拟器配置：Debug (iphonesimulator)"
  echo "----------------------------------------------------------------"
  verify_config "Debug" "iphonesimulator" "generic/platform=iOS Simulator"
  echo
fi

echo "----------------------------------------------------------------"
echo ">>> 工程/源码检查"
echo "----------------------------------------------------------------"
check_pbxproj_ldflags
check_roothidecompat_source
echo

echo "================================================================"
echo " 汇总：PASS=$PASS  FAIL=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  echo " 失败项："
  for f in "${FAILED_CHECKS[@]}"; do echo "   - $f"; done
fi
echo "================================================================"

if [ "$FAIL" -eq 0 ]; then
  echo "ALL CHECKS PASSED"
  exit 0
else
  echo "$FAIL CHECKS FAILED"
  exit 1
fi
