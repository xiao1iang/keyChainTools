# Sileo / Debian 安装

本文说明如何把 `keyChainTools` 打成 Sileo 可直接安装的 `.deb`。

> 状态：已完成本机构建、签名和 deb 包结构校验；**未在真机 Sileo / RootHide / Dopamine 环境实测安装与启动**。

---

## 1. 生成 deb

在仓库根执行：

```sh
bash Scripts/package-deb.sh
```

默认生成两个包：

| 环境 | 产物 | 包架构（control） | App 安装位置（jailbreak root 下） |
| --- | --- | --- | --- |
| Dopamine rootless | `build/packages/keyChainTools_1.0_iphoneos-arm64.deb` | `iphoneos-arm64` | `/Applications/keyChainTools.app`（jailbreak root 为 `/var/jb`） |
| RootHide | `build/packages/keyChainTools_1.0_iphoneos-arm64e.deb` | `iphoneos-arm64e` | `/Applications/keyChainTools.app`（jailbreak root 为随机 jbroot） |

如还需要传统 rootful（unc0ver 等）：

```sh
bash Scripts/package-deb.sh --scheme rootful
# 产物：build/packages/keyChainTools_1.0_iphoneos-arm.deb
```

也可以只生成其中一种：`--scheme rootless`、`--scheme roothide`、`--scheme rootful` 或 `--scheme all`。

## 2. 安装

把对应 `.deb` 传到设备，使用 Sileo 打开安装；或直接放入 Sileo 可访问的文件位置后点击安装。安装完成后 `postinst` 会执行 `uicache` 注册 App。

包内容：

```text
Applications/keyChainTools.app/
├── keyChainTools
├── Info.plist
└── PkgInfo
```

## 3. 与越狱/签名的关系

- 设备构建使用 `CODE_SIGNING_ALLOWED=NO`，由 `Scripts/ldid-sign.sh` 用 ldid 签入 roothide entitlements。
- RootHide 包安装后，App bundle 位于 jbroot 的 `Applications` 下，`RoothideCompat` 可通过 bundle 祖先目录发现 jbroot 并加载 `libroothide`。
- Dopamine rootless 包安装后，App bundle 位于 `/var/jb/Applications`，`RoothideCompat` 进入 `dopamine-rootless` 回退；没有 `libroothide` 也不会崩溃。
- App 最低部署版本为 iOS 15.0。

## 4. 校验

```sh
ls -lh build/packages/*.deb
/usr/bin/ar t build/packages/keyChainTools_1.0_iphoneos-arm64e.deb
# 应看到：debian-binary、control.tar.gz、data.tar.gz
```

更多构建、签名和真机排查说明见 [`Docs/Roothide-Xcode.md`](./Roothide-Xcode.md)。
