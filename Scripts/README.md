# Scripts

keyChainTools 的构建、签名与打包脚本。所有命令都在**仓库根目录**执行。

| 脚本 | 作用 | 产物 |
| --- | --- | --- |
| `package-ipa.sh` | 构建 Release 设备包，ldid 签名，打包通用 `.ipa` | `build/packages/keyChainTools_<version>_unsigned.ipa` |
| `package-trollstore.sh` | 构建并打包 TrollStore 可安装 `.tipa`，可选推送到设备 | `build/packages/keyChainTools.tipa` |
| `package-deb.sh` | 构建并打包 Sileo 可安装 `.deb` | `build/packages/keyChainTools_<version>_iphoneos-*.deb` |
| `package-all.sh` | 一次调用 IPA / TIPA / deb 打包流程 | 以上全部 |
| `ldid-sign.sh` | Xcode Run Script 阶段的 ldid 签名与 entitlements 校验 | 无独立产物 |
| `verify-roothide-build.sh` | 静态验证构建产物、entitlements、链接关系与 pbxproj | 无独立产物 |

## 常用命令

```sh
# 只打 IPA（unsigned / ldid-signed）
bash Scripts/package-ipa.sh

# 只打 TrollStore TIPA
bash Scripts/package-trollstore.sh

# 打 Sileo deb（默认 rootless + roothide）
bash Scripts/package-deb.sh

# 只打 deb 的 RootHide 包
bash Scripts/package-deb.sh --scheme roothide

# 一次生成 IPA + TIPA + deb
bash Scripts/package-all.sh
```

## 前置条件

- macOS + Xcode 命令行工具（`xcodebuild`、`otool`、`codesign`、`plutil`、`zip`、`unzip`）。
- 设备构建需要 `ldid`：

```sh
brew install ldid-procursus
# 或
sudo port install ldid-procursus
```

- `package-deb.sh` 还需要 `ar`、`tar`（macOS 自带）。

## 产物说明

### IPA

- 不包含 Apple 开发者签名或 `embedded.mobileprovision`。
- 适用于 TrollStore 直接安装，或由 Sideloadly / AltStore 等工具重新签名后安装。
- 由 `ldid-sign.sh` 写入工程 entitlements；如果 entitlements 缺少 `keychain-access-groups`，打包时会打印警告，Keychain 访问可能返回 `-34018`。

### TIPA

- TrollStore 专用打包格式（`.ipa` 的变体）。
- 包内主程序路径为 `Payload/keyChainTools.app/keyChainTools`。
- 设置 `TROLLSTORE_DEVICE_IP` 后，可通过 TrollStore 的安装接口推送：

```sh
TROLLSTORE_DEVICE_IP=192.168.1.23 bash Scripts/package-trollstore.sh
```

### deb

- 默认生成 Dopamine rootless（`iphoneos-arm64`）和 RootHide（`iphoneos-arm64e`）两个包。
- 需要传统 rootful 时追加 `--scheme rootful`；`--scheme all` 生成三种。
- 安装后由 `postinst` 执行 `uicache` 注册 App。

## 相关文档

- [`Docs/Roothide-Xcode.md`](../Docs/Roothide-Xcode.md)
- [`Docs/TrollStore.md`](../Docs/TrollStore.md)
- [`Docs/Debian.md`](../Docs/Debian.md)
- [`Docs/PRD.md`](../Docs/PRD.md)