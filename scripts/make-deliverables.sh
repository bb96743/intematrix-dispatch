#!/usr/bin/env bash
# 生成交付材料包：源码（含 git 历史）+ APK + 签名文件 + 文档 + 数据库脚本 + 校验清单
#
# 用法：
#   bash scripts/make-deliverables.sh                  # 输出到 deliverables/
#   bash scripts/make-deliverables.sh --out D:/交付      # 自定义输出目录
#   bash scripts/make-deliverables.sh --allow-dirty    # 工作区不干净也打包（清单里会标注）
#
# 产物：
#   <out>/intematrix-dispatch-v<版本>-<日期>/     材料目录（客户可直接翻阅）
#   <out>/intematrix-dispatch-v<版本>-<日期>.zip  总包（对外发送这一份）
#   <out>/SHA256SUMS-交付包.txt                   总包自身的校验值
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="$ROOT/deliverables"
ALLOW_DIRTY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --allow-dirty) ALLOW_DIRTY=1; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "未知参数：$1（-h 看用法）"; exit 2 ;;
  esac
done

for c in git sha256sum; do
  command -v "$c" >/dev/null || { echo "缺少命令：$c"; exit 1; }
done
if command -v python >/dev/null 2>&1; then PY=python
elif command -v python3 >/dev/null 2>&1; then PY=python3
else echo "缺少 python（用于打总包 zip）"; exit 1
fi

# ---------- 前置检查：工作区干净，保证打包内容 = 某个确定提交 ----------
DIRTY=0
if [ -n "$(git status --porcelain)" ]; then DIRTY=1; fi
if [ "$DIRTY" = 1 ] && [ "$ALLOW_DIRTY" = 0 ]; then
  echo "工作区有未提交改动，先提交再打包；确需打包请加 --allow-dirty"
  git status --short
  exit 1
fi

VER_FULL="$(sed -n 's/^version:[[:space:]]*//p' app/pubspec.yaml | head -1 | tr -d '[:space:]')"
VER_NAME="${VER_FULL%%+*}"
VER_CODE="${VER_FULL##*+}"
[ -n "$VER_NAME" ] || { echo "读不到 app/pubspec.yaml 的 version"; exit 1; }

COMMIT="$(git rev-parse --short HEAD)"
DATE="$(date +%Y%m%d)"
PKG="intematrix-dispatch-v${VER_NAME}-${DATE}"
DIR="$OUT/$PKG"

echo "== 交付材料包 =="
echo "   版本：v${VER_NAME} (${VER_CODE})"
echo "   提交：${COMMIT}$([ "$DIRTY" = 1 ] && echo '（工作区有未提交改动）')"
echo "   输出：$DIR"
echo

rm -rf "$DIR"
mkdir -p "$DIR/01-source" "$DIR/02-apk" "$DIR/03-signing" "$DIR/04-docs" "$DIR/05-database" "$DIR/06-video"

# ---------- 01 源码 ----------
echo "[1/7] 源码（git bundle + 快照 zip）"
git bundle create "$DIR/01-source/intematrix-main.bundle" --all >/dev/null 2>&1
git archive --format=zip --prefix="intematrix-source/" \
  -o "$DIR/01-source/intematrix-source.zip" HEAD

# ---------- 02 APK ----------
echo "[2/7] 师傅端安装包"
shopt -s nullglob
APKS=(release/*.apk)
shopt -u nullglob
if [ ${#APKS[@]} -eq 0 ]; then
  echo "     ！release/ 下没有 APK，包内缺少安装包"
else
  cp "${APKS[@]}" "$DIR/02-apk/"
  echo "     拷入 ${#APKS[@]} 个 APK"
fi

# ---------- 03 签名 ----------
echo "[3/7] 签名文件"
SIGN_DIR="$DIR/03-signing"
cp app/android/keystore/dispatch-release.jks "$SIGN_DIR/"
cp app/android/key.properties "$SIGN_DIR/"
echo "     dispatch-release.jks + key.properties（含密码，仅客户私有保管）"

# ---------- 04 文档 ----------
echo "[4/7] 文档"
cp docs/*.md "$DIR/04-docs/"
cp README.md "$DIR/04-docs/README.md"
cp docs/16-提交材料清单.md "$DIR/00-README.md"

# ---------- 05 数据库 ----------
echo "[5/7] 数据库脚本"
cp backend/src/main/resources/db/schema.sql backend/src/main/resources/db/data.sql "$DIR/05-database/"

# ---------- APK 信息（版本 / 大小 / 签名指纹） ----------
SDK_DIR="$(sed -n 's/^sdk\.dir=//p' app/android/local.properties 2>/dev/null | tr -d '\r' | sed 's|\\\\|/|g; s|\\|/|g')"
APKSIGNER=""
if [ -n "$SDK_DIR" ] && [ -d "$SDK_DIR/build-tools" ]; then
  # Windows 是 apksigner.bat，Linux/macOS 是无后缀脚本；两种都探，允许探不到
  APKSIGNER="$(ls -1 "$SDK_DIR"/build-tools/*/apksigner.bat 2>/dev/null | sort -V | tail -1 || true)"
  if [ -z "$APKSIGNER" ]; then
    APKSIGNER="$(ls -1 "$SDK_DIR"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1 || true)"
  fi
fi

APKINFO="$DIR/02-apk/APK-INFO.txt"
# 版本号：--split-per-abi 会按 ABI 给 versionCode 加偏移（1001/2001/4001），
# 不能只写 pubspec 里的 +1，否则卖出去的包和文档对不上。逐个 APK 读真实值。
AAPT2=""
if [ -n "$SDK_DIR" ] && [ -d "$SDK_DIR/build-tools" ]; then
  AAPT2="$(ls -1 "$SDK_DIR"/build-tools/*/aapt2.exe 2>/dev/null | sort -V | tail -1 || true)"
  if [ -z "$AAPT2" ]; then
    AAPT2="$(ls -1 "$SDK_DIR"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1 || true)"
  fi
fi
{
  echo "# 师傅端安装包信息"
  echo
  echo "- 应用版本名：${VER_NAME}"
  echo "- 打包提交：${COMMIT}"
  echo "- 生成日期：$(date '+%Y-%m-%d %H:%M')"
  echo
  echo "> versionCode 随 ABI 不同：拆分包按 ABI 加偏移，通用包沿用 arm64 的值。"
  echo "> 装机后「我的 → 关于」显示的是所装那一个的真实值，可用来反查装的是哪个包。"
  echo
  for f in "$DIR/02-apk/"*.apk; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"
    bytes="$(stat -c%s "$f" 2>/dev/null || wc -c <"$f")"
    mb="$(awk -v b="$bytes" 'BEGIN{printf "%.1f", b/1048576}')"
    hash="$(sha256sum "$f" | cut -d' ' -f1)"
    vc=""
    [ -n "$AAPT2" ] && vc="$("$AAPT2" dump badging "$f" 2>/dev/null | sed -n "s/^package:.*versionCode='\([0-9]*\)'.*/\1/p" | head -1 | tr -d '\r')"
    echo "## $b"
    [ -n "$vc" ] && echo "- versionCode：**${vc}**"
    echo "- 文件大小：${mb} MB（${bytes} 字节）"
    echo "- SHA-256：\`$hash\`"
    if [ -n "$APKSIGNER" ]; then
      cert="$("$APKSIGNER" verify --print-certs "$f" 2>/dev/null | sed -n 's/^Signer #1 certificate SHA-256 digest: //p' | head -1 | tr -d '\r')"
      [ -n "$cert" ] && echo "- 签名证书 SHA-256：\`$cert\`（已通过 apksigner 校验）"
    fi
    echo
  done
  echo "> 安装：手机允许「安装未知来源应用」后直接打开 APK；登录页可改服务地址，无需重新打包。"
} >"$APKINFO"

# ---------- 06 演示视频 ----------
# 视频 28MB 不适合入库，放在外部目录；可用 VIDEO_DIR=/path 指定，否则按下面顺序找。
echo "[6/7] 演示视频"
VIDEO_DIR="${VIDEO_DIR:-}"
if [ -z "$VIDEO_DIR" ]; then
  for cand in "$ROOT/deliverables/intematrix-dispatch-v1.0.0-20261128/06-video" "$ROOT/video" "$ROOT/06-video"; do
    if [ -d "$cand" ]; then VIDEO_DIR="$cand"; break; fi
  done
fi
if [ -n "$VIDEO_DIR" ] && [ -d "$VIDEO_DIR" ]; then
  cp "$VIDEO_DIR"/* "$DIR/06-video/" 2>/dev/null || true
  VN="$(find "$DIR/06-video" -type f | wc -l | tr -d ' ')"
  echo "     拷入 $VN 个文件（来自 $VIDEO_DIR）"
else
  echo "     ！未找到演示视频目录，06-video 为空（可用 VIDEO_DIR=/path 指定）"
fi

# ---------- 07 校验清单 + 总包 ----------
echo "[7/7] 校验清单与总包"
(
  cd "$DIR"
  find . -type f ! -name 'SHA256SUMS.txt' -print0 | sort -z | xargs -0 sha256sum | tr -d '\r' >SHA256SUMS.txt
)
SUMFILES="$(wc -l <"$DIR/SHA256SUMS.txt" | tr -d ' ')"

ZIP="$OUT/$PKG.zip"
rm -f "$ZIP"
"$PY" - "$DIR" "$ZIP" <<'PY'
import os, sys, zipfile

src, dst = sys.argv[1], sys.argv[2]
src_parent = os.path.dirname(src)
base = os.path.basename(src)
# 已压缩的二进制不再重复压缩，省时间
stored_ext = {'.apk', '.zip', '.bundle', '.jpg', '.png', '.jks'}
count = 0
with zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for root, dirs, files in os.walk(src):
        dirs.sort()
        for name in sorted(files):
            full = os.path.join(root, name)
            rel = os.path.join(base, os.path.relpath(full, src)).replace(os.sep, '/')
            ct = zipfile.ZIP_STORED if os.path.splitext(name)[1].lower() in stored_ext else zipfile.ZIP_DEFLATED
            z.write(full, rel, compress_type=ct)
            count += 1
print(f"     打包 {count} 个文件")
PY

ZIPHASH="$(sha256sum "$ZIP" | cut -d' ' -f1)"
ZIPSIZE="$(awk -v b="$(stat -c%s "$ZIP")" 'BEGIN{printf "%.1f", b/1048576}')"
{
  echo "# 交付包总校验（对外发送整个 zip 时用这一份）"
  echo "# 版本 v${VER_NAME} (${VER_CODE})  提交 ${COMMIT}  生成 $(date '+%Y-%m-%d %H:%M')"
  echo "$ZIPHASH  $PKG.zip"
} >"$OUT/SHA256SUMS-交付包.txt"

echo
echo "== 完成 =="
echo "   材料目录：$DIR"
echo "   总包    ：$ZIP（${ZIPSIZE} MB）"
echo "   总包 SHA-256：$ZIPHASH"
echo "   包内校验：$SUMFILES 个文件，清单 $DIR/SHA256SUMS.txt"
echo
echo "   自检：cd \"$DIR\" && sha256sum -c SHA256SUMS.txt --quiet && echo 校验通过"
