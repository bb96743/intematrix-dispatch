# 变更说明：App 端完工留证（照片 / 签名 / 收费）

| 项 | 内容 |
|---|---|
| 变更日期 | 2026-11-26 |
| 变更类型 | 功能新增（补全既有接口的客户端实现） |
| 影响范围 | 师傅端 Flutter App（`app/`）、App 测试、README |
| 未受影响 | 服务端代码、管理后台、数据库表结构、既有接口契约 |

## 1. 变更背景与目标

服务端早已实现留证三件套与完工闸门：`GET /api/app/orders/{id}/evidence` 会返回 `missing` 清单，`completable=false` 时 `POST /complete` 直接拒绝。但 App 端此前没有任何采集入口，师傅在现场拍完照、签完字也无法提交完工，只能由后台代录，留证的可信度与时效都打折。

本次把照片、客户签名、收费三条采集链路在 App 内接通，目标是：**师傅在客户现场用一台手机走完全部留证，并当场提交完工**。

达成判据：完成采集后 `evidence.completable=true`、`missing=[]` → `POST /complete` 成功，工单置 `COMPLETED` 且 `evidence_ok=1`，时间轴留下完整痕迹。

## 2. 变更清单

### 2.1 新增文件

| 文件 | 说明 |
|---|---|
| `app/lib/core/media.dart` | 相机桥 `CameraService`、图片合成 `ImageComposer`、水印文本 `buildWatermarkText`、异常类型 `CaptureFailure` |
| `app/lib/models/evidence.dart` | `EvidencePhoto` / `EvidenceSignature` / `EvidenceCharge` 三个模型 |
| `app/lib/pages/photo_evidence_sheet.dart` | 照片墙：三档分栏、拍摄、预览确认、上传、查看大图、删除 |
| `app/lib/pages/signature_page.dart` | 全屏手写签名板，含已有签名回显与覆盖提示 |
| `app/lib/pages/charge_sheet.dart` | 收费登记：上门费 / 材料费 / 支付方式 / 收款人 / 备注 |
| `app/android/app/src/main/res/xml/file_paths.xml` | FileProvider 路径白名单（仅 `cacheDir/evidence`） |
| `app/test/media_test.dart` | 合成逻辑 5 个纯 `test()` 用例 |

### 2.2 修改文件

| 文件 | 改动 |
|---|---|
| `app/lib/core/api.dart` | 新增 `upload()`（手写 multipart，不引 http 包）与 `fileUrl()`（相对路径补全为可访问地址） |
| `app/lib/core/format.dart` | 新增 `fmtStamp()`（`yyyy-MM-dd HH:mm:ss`）与 `toIsoLocal()`，水印与后端展示共用同一时间口径 |
| `app/lib/models/order.dart` | `EvidenceSummary` 扩展为前 / 后 / 现场三档计数、签名与收费对象、`missing` 列表 |
| `app/lib/pages/order_detail_page.dart` | 留证卡片三行可点、照片缩略带、签名缩略图、收款摘要、服务中三个快捷按钮、缺口弹窗「去补齐」 |
| `app/android/.../MainActivity.kt` | 新增相机 MethodChannel（`tech.intematrix.dispatch/camera`） |
| `app/android/app/src/main/AndroidManifest.xml` | 声明 `FileProvider`（authority `${applicationId}.fileprovider`） |
| `app/test/app_flow_test.dart` | 新增 3 个留证用例；相机通道打桩（未打桩的通道在测试里会一直挂住而非抛异常） |
| `app/test/fake_http.dart` | 留证状态存储与 photos / signature / charges 路由 |
| `README.md` | 功能清单补「完工留证」段落，测试用例数由 10 更正为 18 |

## 3. 功能说明

### 3.1 照片采集

流程：调系统相机 → 拿到原图字节 → `dart:ui` 烧水印 → 预览确认（「重拍 / 使用这张」）→ 上传 → 登记到工单。

- **水印内容**（左下角，半透明黑底白字，带阴影）：`工单 WO20261125001` / `2026-11-26 10:30:05` / `坐标 114.402315, 30.511286` / 客户地址（限宽 72%，超出省略）。
- **输出规格**：按 1080 宽等比缩放后导出 PNG；字号以 1080 宽为基准（标题 30、正文 23）并 clamp，横拍竖拍都不会过大或看不清。
- **分档**：`BEFORE` / `AFTER` / `SITE` 三档独立照片墙，各自可拍、可删（仅服务中）、可看大图。
- **服务端强校验**：水印文本必须包含工单号且匹配时间正则，否则返回 `PHOTO_WATERMARK_MISSING`。所以 App 不做「可选水印」，缺字段就是无效留证。
- **定位不阻塞**：拍照前会尝试取一次定位补坐标，取不到只少一行坐标，不影响拍照与上传。

### 3.2 客户签名

- 全屏手写板，支持多笔；笔迹用中点二次贝塞尔平滑，单点采样画成小圆，采样稀疏时不出折角。
- 导出透明 PNG，`pixelRatio = 2.4`（避免后台缩放后锯齿）。
- 提交字段：`customerName`、`imageUrl`、`deviceId`（`APP-{工号}`）；IP 与 UA 由服务端从请求头取，客户端不伪造。
- **只有姓名不算签名**：至少一笔包含 2 个以上采样点才允许提交，避免出现「有名字、无笔迹」的假留证。
- 已有签名会回显缩略图与签署时间，重签明确提示「会覆盖原签名」，且服务端在时间轴留痕。

### 3.3 收费登记

- 上门费、材料费分列录入，应收合计实时计算。
- **材料费锁定**：工单 `materialFee > 0` 说明配件核销已累计，此时材料费只读——手改会让工单金额与库存流水对不上。
- **现金必须填收款人**，默认带出当前登录人姓名；扫码走后端收款网关。
- **未支付要明说**：接口返回 `payStatus != PAID` 时提示「收款已登记但尚未支付成功，请引导客户重新支付」，不能让师傅误以为款已到账。
- **已收款只读**：`paid == true` 时整张表单锁定，按钮显示「已收款」，防止二次提交覆盖支付记录。

### 3.4 工单详情串联

- 留证卡片三行（照片 / 客户签名 / 收款登记）均可点击进入采集页，行内显示完成状态与摘要（`前 1 · 后 0 · 现场 0`）；下方附照片缩略带、签名缩略图与收款金额 / 支付方式。
- 服务中额外给「拍照 / 客户签名 / 登记收费」三个快捷按钮，少一层点击。
- 点「提交完工」被拦时，弹窗逐条列出 `missing`，点「去补齐」直接打开对应采集页，而不是只告诉师傅"你还差东西"。
- 完工后签名入口切换为只读查看，避免误以为还能补签。

## 4. 接口契约（本次未新增接口，仅调用既有能力）

| 方法 | 路径 | 用途 | 关键入参 |
|---|---|---|---|
| POST | `/api/files/upload` | 上传图片 | multipart，字段名 `file` |
| POST | `/api/app/orders/{id}/photos` | 登记照片 | `photoType`、`url`、`watermarkText`、`shotAt`、`shotLng`、`shotLat` |
| DELETE | `/api/app/photos/{photoId}` | 删除照片 | —（仅本人、仅服务中） |
| POST | `/api/app/orders/{id}/signature` | 保存签名 | `customerName`、`imageUrl`、`deviceId` |
| POST | `/api/app/orders/{id}/charges` | 登记收费 | `doorFee`、`materialFee`、`payMethod`、`cashReceiver`、`remark` |
| GET | `/api/app/orders/{id}/evidence` | 留证总览 | — |
| POST | `/api/app/orders/{id}/complete` | 提交完工 | — |

完工判定（服务端 `collectMissing`）：

1. `photo.required_types`（默认 `BEFORE,AFTER`，可配置）每一档至少 1 张，且水印含工单号；
2. 存在客户签名；
3. 存在收费记录且 `payStatus = PAID`。

`SITE`（现场）照片不参与完工判定，属补充证据。

## 5. 关键设计决策

| 决策 | 原因与代价 |
|---|---|
| 不引 `camera` 插件，改用系统相机 + MethodChannel | camera 插件要自己接管预览与生命周期，政企定制机型兼容性差；系统相机是用户最熟的取景器，还能用到厂商夜景算法。代价：无法做实时取景叠加水印，只能拍完合成；机型无相机应用时需兜底提示 |
| 水印在 Dart 侧烧，而非服务端 | 师傅拍完立刻看到成品，「重拍」成本最低；服务端只做文本校验，不重复造图。代价：水印可被伪造，见 §8 |
| 不声明 `CAMERA` 权限 | `ACTION_IMAGE_CAPTURE` 由系统相机代拍，App 自身无需持权限，避免首次使用被拒后还要引导去设置页 |
| 用 `FileProvider` 而非 `file://` | Android 7+ 的 StrictMode 会拦 `file://` 外传，且 targetSdk 24 起必须；`file_paths.xml` 只暴露 `cacheDir/evidence` |
| multipart 手写而非引 `http` / `dio` | 项目已有零依赖的 `Api`，为一次上传引一个包不划算；顺带验证了 boundary 带引号时 Tomcat 也能正常解析 |
| 拍照原图读完即删 | 原图存 `cacheDir/evidence`，Dart 收到字节后立即删除，不占用户存储、不留隐私残片 |
| 材料费 / 已收款双锁定 | 前者保证工单金额与库存流水一致，后者防止覆盖已支付记录 |

## 6. 兼容性与影响面

- **仅客户端变更**：服务端、后台、表结构零改动；旧版 App 不受影响（它们本来就没有留证入口，行为与之前一致）。
- **新增组件**：`FileProvider`（`${applicationId}.fileprovider`）与 `res/xml/file_paths.xml`；已在合并后的 release 清单中核对存在。
- **无新增三方依赖**：`pubspec.yaml` 仍只有 `material_ui`、`cupertino_icons`。
- **构建参数**：minSdk 24 / targetSdk 36；release APK 48.9MB。
- **权限**：沿用 `INTERNET`、`ACCESS_NETWORK_STATE`、`ACCESS_FINE_LOCATION`、`ACCESS_COARSE_LOCATION`，未新增敏感权限。

## 7. 验证记录

| 项 | 结果 |
|---|---|
| `flutter analyze` | No issues found（8.8s） |
| `flutter test` | **18 / 18 通过**（6s）：app_flow 12 + media 5 + widget 1 |
| 合成逻辑（纯 `test()`） | 水印文本格式与坐标可选、时间格式过服务端正则、水印后仍可解码且输出 1080 宽、签名导出尺寸 `size * 2.4`、空笔迹不抛异常 |
| 真实后端联调 | 上传 → 登记 BEFORE/AFTER → 签名「李文静」→ 收费 60 + 25 现金 → `evidence.completable=true`、`missing=[]` → `POST /complete` 成功；WO20261125007 置 COMPLETED、`evidenceOk=1`，时间轴 6 条（含两张照片、签名、收费） |

联调用 Dart 真实 `HttpClient` 发 multipart（而非 curl），以确保 App 实际用的上传代码路径被覆盖。

## 8. 已知限制与后续项

1. **图片链路的端到端用例缺口**：widget 测试运行在 FakeAsync 假时钟下，`instantiateImageCodec` / `toImage` 的回调永不触发（给 3 秒真实等待也不够）。因此照片合成只能放在纯 `test()` 里验证产物，widget 层仅覆盖「无相机时的兜底提示」。真机验证通过。
2. **空签名只在 UI 层拦截**：直接调接口提交只有姓名的签名，服务端目前不校验笔迹。若需强约束，可在服务端增加「签名图非空白」的像素校验。
3. **扫码支付未做回调轮询**：当前仅在登记后检查一次 `payStatus`，未支付的工单需人工再次登记。生产环境应接支付回调后自动置 PAID。
4. **水印可伪造**：水印由客户端合成，理论上可上传任意带正确文本的图片。若留证需具备强证据力，建议服务端二次盖章（服务端时间戳 + 签名）或对接可信时间源。
5. **`SITE` 照片非必需**：是否强制由 `photo.required_types` 配置决定，当前默认只要求安装前后。

## 9. 回滚方案

删除 §2.1 的 7 个新增文件，回退 §2.2 的 9 处修改，重新构建 APK 即可。

- 无数据库迁移、无接口变更，回滚不存在数据风险；
- 已上传的照片、签名、收费记录保留在库中，后台详情抽屉仍可查看，不会因回滚丢证据。
