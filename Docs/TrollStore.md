# TrollStore 兼容与 TIPA 打包

本文说明 `keyChainTools` 在**未越狱**设备上通过 TrollStore 安装运行的方式。

> 越狱设备通过 Sileo 安装 `.deb` 见 [`Docs/Debian.md`](./Debian.md)。

> 状态：已完成本机编译、ldid 签名、`otool`/`codesign` 静态校验与模拟器启动验证；
> **未在真机 TrollStore 环境实测**（当前无 iOS 设备连接），真机安装/启动需自行验证。

---

## 1. TrollStore 官方支持范围

完整版 TrollStore 2.1.1 的官方支持范围：

- iOS 14.0 beta2 – 16.6.1
- iOS 16.7 RC (20H18)
- iOS 17.0

**iOS 17.0.1 及更高版本没有 TrollStore**；TrollStore Lite 必须先越狱才能使用。

本 App 的最低部署版本为 **iOS 15.0**。因此在目标设备系统确实处于上述 TrollStore
支持范围内的前提下，本 App 可覆盖 **iOS 15.0 – 17.0**。

---

## 2. 构建与打包

前置条件：macOS + Xcode，并安装 `ldid`（任选其一）：

```sh
brew install ldid-procursus
sudo port install ldid-procursus
```

在仓库根执行：

```sh
bash Scripts/package-trollstore.sh
```

脚本会：

1. 用 `xcodebuild -project keyChainTools.xcodeproj -scheme keyChainTools -sdk iphoneos
   -configuration Release -destination 'generic/platform=iOS'
   -derivedDataPath build/TrollStoreDD CODE_SIGNING_ALLOWED=NO build` 构建；
2. 由工程内的 `Scripts/ldid-sign.sh`（Run Script 构建阶段）用 `ldid` 把 entitlements
   签进主可执行文件；
3. 校验：主程序存在、`otool -L` 不含 `@loader_path/.jbroot/usr/lib/libroothide.dylib`、
   entitlements 含 `platform-application` 与 `com.apple.private.security.no-sandbox`；
4. 生成 **`build/packages/keyChainTools.tipa`**，包内主程序路径为
   `Payload/keyChainTools.app/keyChainTools`。

脚本只读取/构建，不写入 `libs`，也不修改 entitlements。

---

## 3. 通过 TrollStore 安装

把 `build/packages/keyChainTools.tipa` 传到设备，用 TrollStore 打开安装
（或使用 TrollStore 的“Install IPA/TIPA”入口）。TrollStore 会保留 `ldid` 写入的
任意 entitlements。

### 可选：脚本直接推送到 TrollStore

设置设备 IP 后，脚本会通过 TrollStore 的安装接口推送：

```sh
TROLLSTORE_DEVICE_IP=192.168.1.23 bash Scripts/package-trollstore.sh
```

底层请求为：

```sh
curl -f "http://${TROLLSTORE_DEVICE_IP}:1222/install/keyChainTools.tipa" -T build/packages/keyChainTools.tipa
```

**推送失败的处理**：脚本会打印警告并**以非零退出码结束**，但已生成的
`build/packages/keyChainTools.tipa` 会保留，可手动安装。

---

## 4. 运行时与 entitlements

- TrollStore 会保留 `ldid` 的 entitlements；现有四个 roothide entitlements 加
  `platform-application` 足以支持 TrollStore 应用。
- 在**未越狱、无 RootHide/Dopamine 环境**的设备上，`RoothideCompat` 会走 `stub`
  backend，日志形如 `[RoothideCompat] backend=stub jbroot=(none)`；App 不会尝试加载
  `libroothide`。

---

## 5. 为什么最低是 iOS 15

- 完整 TrollStore 的支持范围从 iOS 14.0 beta2 起，但本 App 的示例数据层原先依赖
  SwiftData（iOS 17），界面使用 `NavigationSplitView`（iOS 16）。为兼容 TrollStore，
  已将数据层改为 iOS 15 可用的 `ObservableObject` + `Codable` JSON 持久化，界面改为
  `NavigationView`，因此把最低部署版本定为 **iOS 15.0**。
- 提醒：不要在 iOS 17.0.1 及更高版本的未越狱设备上期待 TrollStore。
