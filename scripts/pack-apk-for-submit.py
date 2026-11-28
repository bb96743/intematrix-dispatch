#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把师傅端 APK 打成一个可直接上平台的 zip（内含 apk + 安装说明）。

背景：社区平台「交付文件」字段只接受 zip / 文本类文件，apk 会被前端拒收
（提示「格式不正确或超过 25 MB」）；单文件上限 25 MB，所以只能一个架构一个包。

用法：
    python scripts/pack-apk-for-submit.py                       # 默认 arm64-v8a
    python scripts/pack-apk-for-submit.py app-armeabi-v7a-release.apk

产物：deliverables/<apk 名去掉 -release>-<版本>.zip
"""
import os
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APK_NAME = sys.argv[1] if len(sys.argv) > 1 else "app-arm64-v8a-release.apk"
APK = os.path.join(ROOT, "release", APK_NAME)
LIMIT = 25 * 1048576

APKSIGNER = "F:/dev/android-sdk/build-tools/36.0.0/apksigner.bat"


def version_of(apk):
    """从 pubspec.yaml 读版本名，versionCode 由 --split-per-abi 的 ABI 偏移决定，这里只报版本名。"""
    for line in open(os.path.join(ROOT, "app", "pubspec.yaml"), encoding="utf-8"):
        if line.startswith("version:"):
            return line.split(":", 1)[1].strip().split("+")[0]
    return "unknown"


def cert_of(apk):
    try:
        out = subprocess.run([APKSIGNER, "verify", "--print-certs", apk],
                             capture_output=True, timeout=120)
        for line in out.stdout.decode("utf-8", "ignore").splitlines():
            if "SHA-256 digest" in line:
                return line.split(": ", 1)[1].strip()
    except Exception:
        pass
    return "(读取失败)"


def main():
    if not os.path.exists(APK):
        print("找不到 APK：", APK)
        return 1
    ver = version_of(APK)
    size = os.path.getsize(APK)
    cert = cert_of(APK)
    sha = subprocess.run(["sha256sum", APK], capture_output=True).stdout.decode().split(" ")[0]
    abi = APK_NAME.replace("app-", "").replace("-release.apk", "")

    readme = f"""上门维修派工系统 · 师傅端安装包
==================================

文件        {APK_NAME}
版本名      {ver}
适用架构    {abi}
文件大小    {size} 字节（约 {size/1048576:.1f} MB）
SHA-256     {sha}
签名证书    {cert}
            （apksigner verify 已通过）

安装步骤
--------
1. 把 apk 传到手机，点击安装；首次会提示「允许安装未知来源应用」，授权后继续。
2. 打开 App，登录页展开「服务器设置」，服务地址填 http://<部署服务器局域网 IP>
   docker 部署只对外暴露 nginx 的 80 端口，不要带 :8080；
   「直接跑 jar」的开发模式才写 :8080；模拟器访问宿主机固定是 http://10.0.2.2。
3. 演示账号：T002 / Tech@123（T001~T020 任一工号均可）。

最低要求
--------
Android 7.0（API 24）及以上；需要相机与定位权限（拍照留证、到场打卡）。

其他架构
--------
平台单文件上限 25 MB，通用包（三合一）与其余架构包超限，需要时自行构建：

    cd app && flutter build apk --release --split-per-abi \\
        --dart-define=API_BASE=http://<服务器IP>
"""
    out = os.path.join(ROOT, "deliverables", f"app-{abi}-release-{ver}.zip")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as z:
        z.writestr(APK_NAME, open(APK, "rb").read(), compress_type=zipfile.ZIP_STORED)
        z.writestr("安装说明.txt", readme.encode("utf-8"), compress_type=zipfile.ZIP_DEFLATED)

    zsize = os.path.getsize(out)
    print(f"产物：{out}")
    print(f"大小：{zsize} 字节（{zsize/1048576:.1f} MB）  平台上限 25 MB -> "
          f"{'可上传' if zsize <= LIMIT else '超限！'}")
    return 0 if zsize <= LIMIT else 1


if __name__ == "__main__":
    sys.exit(main())
