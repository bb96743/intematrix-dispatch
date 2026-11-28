师傅端 APK 存放目录：把 app-arm64-v8a-release.apk 等放进本目录，
Nginx 会以 http://<host>/download/ 提供下载。

四个包（详见交付包 `02-apk/APK-INFO.txt`）：

| 文件 | 架构 | versionCode | 用途 |
|---|---|---|---|
| `app-arm64-v8a-release.apk` | arm64-v8a | 2001 | 默认，2017 年以后的手机 |
| `app-armeabi-v7a-release.apk` | armeabi-v7a | 1001 | 32 位老机型 |
| `app-x86_64-release.apk` | x86_64 | 4001 | 模拟器 / 英特尔平板 |
| `app-universal-release.apk` | 三合一 | 2001 | 不确定机型时用 |

`--split-per-abi` 会给 versionCode 按 ABI 加偏移，属正常现象。
