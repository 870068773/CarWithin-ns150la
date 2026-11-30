#!/usr/bin/env bash
# 从已有的 CarWithin 安装包（ipa）或已解包的 .app 中提取配件认证身份三件套。
#
# 用法：
#   bash Tools/extract-identity.sh /path/to/CarWithin.ipa [输出目录]
#   bash Tools/extract-identity.sh /path/to/Payload/App.app [输出目录]
#
# 三份文件 certificate.p7b / leaf.cer / private.x963 不随源码分发，
# 也不应提交到任何公开仓库。本脚本只在本地整理文件，不上传任何内容。

set -euo pipefail

SRC="${1:-}"
OUT="${2:-./identity-out}"
TARGETS=(certificate.p7b leaf.cer private.x963)

if [ -z "$SRC" ]; then
  echo "用法: bash Tools/extract-identity.sh <ipa 或 .app 路径> [输出目录]" >&2
  exit 2
fi

if [ ! -e "$SRC" ]; then
  echo "路径不存在: $SRC" >&2
  exit 2
fi

CLEANUP=""
SCAN_ROOT=""

if [ -d "$SRC" ]; then
  SCAN_ROOT="$SRC"
  echo "扫描已解包目录: $SCAN_ROOT"
else
  case "$SRC" in
    *.ipa|*.IPA)
      CLEANUP="$(mktemp -d)"
      echo "解包 ipa: $SRC"
      unzip -q "$SRC" -d "$CLEANUP"
      SCAN_ROOT="$CLEANUP"
      ;;
    *)
      echo "不支持的输入类型，需要 .ipa 文件或 .app 目录" >&2
      exit 2
      ;;
  esac
fi

mkdir -p "$OUT"
OUT_ABS="$(cd "$OUT" && pwd)"

missing=0
echo ""
echo "提取结果:"
for name in "${TARGETS[@]}"; do
  hit="$(find "$SCAN_ROOT" -type f -name "$name" 2>/dev/null | head -n 1 || true)"
  if [ -n "$hit" ]; then
    cp -f "$hit" "$OUT_ABS/$name"
    size="$(wc -c < "$OUT_ABS/$name" | tr -d ' ')"
    printf '  %-18s %6s 字节  -> %s\n' "$name" "$size" "$OUT_ABS/$name"
  else
    printf '  %-18s 缺失\n' "$name"
    missing=1
  fi
done

if [ -n "$CLEANUP" ]; then
  rm -rf "$CLEANUP"
fi

if [ "$missing" -ne 0 ]; then
  echo ""
  echo "有文件未找到：只有本身就带配件认证身份的安装包才含有这三份文件。" >&2
  exit 1
fi

echo ""
echo "下一步:"
echo "  1) 三个文件导入 App：打开 CarWithin，在认证身份导入入口选择这三份文件；"
echo "     或把三个文件放进 App 沙盒的 Documents/IdentityImport/ 后重启 App。"
echo "  2) 身份材料等同凭据，不要提交到仓库、不要发到公开群组或网盘。"
