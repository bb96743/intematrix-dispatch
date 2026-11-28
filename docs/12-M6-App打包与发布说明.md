# M6 App 完善与打包说明

> 范围：release 签名与 APK 打包、登录态与服务地址持久化、工单详情导航/拨号、版本号展示、全局异常兜底。
> 完成时间：2026-11-27。对应验收第 10 条（APK + 签名文件 + 密钥不写死）与第 8 条（App ≥9 页）。
> 图标（`ic_launcher`）本轮按要求保留默认，见 §9 待办。

---

## 1. 签名与密钥

### 1.1 生成 keystore

```bash
source scripts/dev-env.sh
cd app
keytool -genkeypair -v -storetype PKCS12 \
  -keystore android/keystore/dispatch-release.jks \
  -alias dispatch -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=InteMatrix Dispatch, OU=Delivery, O=InteMatrix, L=Wuhan, ST=Hubei, C=CN"
```

已有 keystore 不要重新生成：`applicationId` 相同但签名不同会导致无法覆盖安装。

### 1.2 key.properties

`app/android/key.properties`（**不入库**，已在 `android/.gitignore`）承载四个字段：

| 字段 | 说明 |
|---|---|
| `storeFile` | 相对 `app/android/` 的 keystore 路径，也支持绝对路径 |
| `storePassword` | keystore 密码 |
| `keyAlias` | 密钥别名，当前为 `dispatch` |
| `keyPassword` | 密钥密码（PKCS12 下与 keystore 密码一致） |

仓库只提交 `app/android/key.properties.example`。交付时 keystore 与密码另行单独提供，不随源码仓库分发。

CI 或不落盘场景可用环境变量覆盖，优先级高于文件：

```bash
export DISPATCH_STORE_PASSWORD=***
export DISPATCH_KEY_PASSWORD=***
```

### 1.3 缺配置不产出 debug 签名包

`android/app/build.gradle.kts` 里的 `hasReleaseKeystore` 会检查 `key.properties` 与 keystore 文件是否都在；
`gradle.taskGraph.whenReady` 里再判一次——只要本次构建包含 release 任务且密钥缺失，直接抛 `GradleException` 中断，
避免出现「以为打了正式包、实际是 debug 签名」这种交付事故。

### 1.4 校验

```bash
$ANDROID_HOME/build-tools/36.0.0/apksigner.bat verify --print-certs --verbose \
  build/app/outputs/flutter-apk/app-release.apk
```

本轮实测输出：

```
Verifies
Verified using v2 scheme (APK Signature Scheme v2): true
Signer #1 certificate DN: CN=InteMatrix Dispatch, OU=Delivery, O=InteMatrix, L=Wuhan, ST=Hubei, C=CN
Signer #1 certificate SHA-256 digest: 754eaef4ae97fd806ed44838eff35c213b9a654e3bd028d851b77fdceca803f5
```

`minSdk = 24`，v2 方案即可覆盖全部目标机型（v1 的 JAR 签名只对 API < 24 有意义）。

---

## 2. 打包与产物

```bash
cd app
flutter build apk --release                  # 通用包，任何机型可装
flutter build apk --release --split-per-abi  # 按 ABI 拆分，交付包更小
```

| 产物 | 大小 | 用途 |
|---|---|---|
| `app-release.apk` | 51.0 MB | 通用包，交付给客户直接安装 |
| `app-arm64-v8a-release.apk` | 18.8 MB | 主流真机（推荐分发） |
| `app-armeabi-v7a-release.apk` | 16.7 MB | 老旧 32 位机型 |
| `app-x86_64-release.apk` | 20.1 MB | 模拟器调试 |

拆分后单包体积下降约 63%，主要来自去掉另外两套 ABI 的 Flutter 引擎。三个分架构包与通用包使用同一张证书签名。

`versionName / versionCode` 取自 `pubspec.yaml` 的 `version: 1.0.0+1`，改了要同步 `flutter build` 重新出包。

---

## 3. 登录态与服务地址持久化

此前 App 的 token 只在内存里，杀进程就要重新登录，真机上还得每次手打电脑 IP。
本轮加了一条原生存储通道 `tech.intematrix.dispatch/store`（`MainActivity` 直接读写 `SharedPreferences`，不引第三方插件），Dart 侧封装在 `lib/core/store.dart`。

| 键 | 内容 |
|---|---|
| `baseUrl` | 上次登录成功的服务地址 |
| `token` | JWT |
| `username` / `realName` | 展示用 |
| `technician` | 工号、城市、区域、评分、在手单量的 JSON 缓存 |

冷启动流程（`Session.restore()`）：

1. 读回 `baseUrl` 与 `token`，**先用缓存档案把界面点亮**（断网也能进首页，不白屏）；
2. 后台请求 `GET /api/app/profile` 刷新档案并回写缓存；
3. 只有后端明确返回 401（token 过期 / 账号被停用）才清本地登录态回到登录页；
4. 退出登录保留 `baseUrl`、清掉 token 与档案，下次换个账号不用重输 IP。

密码从不落盘。`/api/app/profile` 是本轮新增接口，返回结构与登录响应的 `technician` 完全一致，客户端复用同一套解析。

---

## 4. 工单详情：导航与拨号

- **导航**：客户卡片地址行右侧加「导航」，走 `geo:lat,lng?q=地址` 调起系统地图选择器；
- **拨号**：客户手机号旁加「拨号」，走 `ACTION_DIAL` 只填号码、不直接外呼，因此不需要 `CALL_PHONE` 权限；
- 两者都由 `tech.intematrix.dispatch/system` 通道实现，失败（没装地图 / 无拨号盘 / 坐标为空）时返回可读原因，页面弹提示并**自动复制地址**，师傅不会卡在「点了没反应」。

不内嵌地图 SDK 的原因：高德/百度都要申请 Key 并绑定包名 + 签名指纹，换签名或改包名就失效，交付环境不可控；`geo:` 协议由系统分发，装了哪家地图就让用户选哪家。

---

## 5. 版本号与全局异常

- 「我的 → 关于」显示 `版本 1.0.0 (1)`，取自 APK 本身的 `versionName/longVersionCode`（原生 `appVersion` 方法），而不是 Dart 常量，避免与安装包不一致；
- `main()` 改为 `runZonedGuarded` + `PlatformDispatcher.onError` + `FlutterError.onError`，未捕获异常不再让进程静默退出；
- `ErrorWidget.builder` 替换为可读提示卡（release 下不再是一块灰色），异常详情只在 debug 包展示。

---

## 6. 登录页预填策略

| 字段 | debug 包 | release 包 |
|---|---|---|
| 服务地址 | 上次使用地址，缺省 `http://10.0.2.2`（nginx 80 端口） | 同左，或打包时 `--dart-define=API_BASE=...` 预置 |
| 工号 | 预填 `T002` | 空 |
| 密码 | 预填 `Tech@123` | 空 |

演示账号只出现在 debug 包，正式包不向师傅暴露测试密码。

---

## 7. 真机安装与演示

1. docker 部署下只有 nginx 的 80 端口对外（后端 8080 不发布），手机与电脑同一局域网；
2. 安装 `app-arm64-v8a-release.apk`（或通用包），首次启动在登录页填 `http://<电脑IP>`；若是「直接跑 jar」的开发模式，才填 `http://<电脑IP>:8080`；
3. 演示账号 `T002 / Tech@123`；
4. **模拟器演示定位**：Android 模拟器用 `Extended controls → Location` 设点，同时把后台「系统配置」里的 `checkin.allow_mock` 置为 `true`，否则模拟定位会被判异常（这是刻意保留的防作弊规则）；
5. 导航演示：模拟器通常没有地图 App，会走「复制地址」兜底，真机演示效果更完整。

---

## 8. 校验记录

| 项目 | 结果 |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | 22/22 通过（新增「工单详情可拨号与导航」；「我的」补版本号断言） |
| `./gradlew :app:signingReport` | release 变体指向 `android/keystore/dispatch-release.jks`，alias `dispatch` |
| `flutter build apk --release` | 成功，51.0 MB |
| `flutter build apk --release --split-per-abi` | 成功，arm64 18.8 MB / v7a 16.7 MB / x86_64 20.1 MB |
| `apksigner verify` | 四个包均通过，证书 SHA-256 `754eae…03f5` |
| `GET /api/app/profile` | 带 token 返回 `username/realName/technician`；无 token 返回 `2001 请先登录` |

> M7 收口时 App 又加了「修改密码」入口与 3 个用例，当前为 **25/25 通过**，APK 已重新打包（arm64 18.9 MB / v7a 16.7 MB，证书未变）。

> 本机没有可用的 Android 模拟器（`adb devices` 为空，`emulator -list-avds` 无 AVD），
> 真机安装与「杀进程后仍是登录态」需要在有设备的环境补一次，步骤见 §7。

---

## 9. 已知限制与待办

| 项 | 说明 |
|---|---|
| 应用图标 | 仍是 Flutter 默认图标，未替换（本轮按需求保留） |
| 照片离线重试 | 上传失败只提示重拍，没有离线队列；弱网演示建议先拍后传 |
| 代码混淆 | 未开 R8/minify（收益小、自定义原生通道验证成本高），包体主要来自 Flutter 引擎 |
| 明文 HTTP | `usesCleartextTraffic=true`，适配内网 HTTP 部署；上 HTTPS 后应收紧为 `network_security_config` |
| 三份仓库提交历史 | 当前工作区尚未 `git init`，验收第 10 条要求的「提交历史」需在 M7 补齐 |
