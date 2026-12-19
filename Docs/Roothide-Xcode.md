# RootHide / Xcode 运行说明

本文说明 `keyChainTools` 在 RootHide 越狱环境下的 Xcode 构建、签名与运行方式，以及如何用脚本验证修复是否生效。

> 未越狱设备通过 TrollStore 安装（TIPA 打包）见 [`Docs/TrollStore.md`](./TrollStore.md)。
> 越狱设备通过 Sileo 安装（Debian 打包）见 [`Docs/Debian.md`](./Debian.md)。

> 状态：当前仅完成本机编译与静态验证（`otool` / `nm` / `codesign` / `ldid`）。**未在真机或真越狱环境实测**，真机行为需用户自行验证。

---

## 1. 三个问题与修复方式

### 1.1 `.jbroot` 不存在导致启动崩溃

**问题**：之前工程用 RootHide devkit 的 `libroothide.tbd` 直接硬链接
`@loader_path/.jbroot/usr/lib/libroothide.dylib`。Xcode 会把 App 装进普通的 App
容器（不在 `jbroot` 内），启动时 `dyld` 找不到这个库，于是崩溃。

**修复**：不再静态链接 `libroothide`。改由 `keyChainTools/Supporting/RoothideCompat.m`
在**运行时**发现 `jbroot`（枚举可能的挂载点/环境），再用 `dlopen` 加载
`libroothide` 并 `dlsym` 解析 `jbroot` / `rootfs` / `jbrand` 等符号。
主可执行文件因此不再携带 `@loader_path/.jbroot/...` 依赖。

### 1.2 缺少越狱所需 entitlements

**问题**：普通 App 的签名没有越狱环境需要的权限，访问越狱路径/容器会被拒绝。

**修复**：在 `keyChainTools/Supporting/keyChainTools.entitlements` 中声明：

- `platform-application`
- `com.apple.private.security.no-sandbox`
- `com.apple.private.security.storage.AppBundles`
- `com.apple.private.security.storage.AppDataContainers`

Debug 额外包含 `get-task-allow`（便于调试）。

Xcode 对 `iphoneos` 目标使用 `CODE_SIGNING_ALLOWED=NO` 关闭系统签名，改由
`Scripts/ldid-sign.sh` 用 `ldid` 把上面的 entitlements 真正签进主可执行文件。

### 1.3 设备环境差异

- **roothide**：主要支持目标。通过运行时发现 `jbroot` 加载 `libroothide`。
- **Dopamine rootless（`/var/jb`）**：作为兼容回退，检测到 rootless 布局时按 `/var/jb` 处理。
- **其他越狱**：不承诺支持。

---

## 2. 构建要求

1. 安装 `ldid`（任选其一）：
   ```sh
   brew install ldid-procursus          # Homebrew（推荐）
   sudo port install ldid-procursus     # MacPorts（推荐）
   ```
   确认可用：`ldid --help`（或直接运行 `ldid` 查看用法）。

2. Xcode 运行目标选 **iphoneos（真机）**，工程/命令行使用：
   ```sh
   CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
   ```
   关闭 Xcode 的系统代码签名，构建后由 `Scripts/ldid-sign.sh`（Run Script 构建阶段）
   用 `ldid` 签名并注入 entitlements。

3. 若要在设备上安装 **unsigned / fakesigned** 的 App，需要设备已具备相应的安装环境
   （例如 AppSync Unified 或 TrollStore / JBDev 之类，视你的越狱与工具链而定）。
   具体步骤因环境而异，**请按你实际使用的工具文档操作，本文不写死未经验证的步骤**。

---

## 3. 运行时 backend 检测

`RoothideCompat` 在 App 启动时（`keyChainToolsApp.init`）会调用 `rh_compat_backend()` 并按顺序探测并选择 backend，所有日志以 **`[RoothideCompat]`** 为前缀：

| backend | 含义 |
| --- | --- |
| `roothide` | 找到并成功 `dlopen` 了 `libroothide`，使用真实 `jbroot`/`rootfs`/`jbrand`。 |
| `roothide-path` | 识别到 RootHide 路径布局，但以路径方式解析 `jbroot`。 |
| `dopamine-rootless` | 未找到 `libroothide`，回退到 Dopamine rootless（`/var/jb`）布局。 |
| `stub` | 以上都不满足，使用 stub：路径原样返回，`jbrand()==0`。 |

排查时可在 Console.app 过滤 `[RoothideCompat]` 查看当前选中的 backend 与失败原因。

---

## 4. 验证命令

### 4.1 一键验证脚本

```sh
bash Scripts/verify-roothide-build.sh                    # 验证 Debug + Release(iphoneos) + 模拟器 Debug
bash Scripts/verify-roothide-build.sh CONFIGURATION=Debug   # 只验证 Debug
bash Scripts/verify-roothide-build.sh CONFIGURATION=Release # 只验证 Release
```

脚本使用 `-derivedDataPath build/VerifyDD` 构建，检查：

- **[a]** 主可执行文件不再链接 `@loader_path/.jbroot/usr/lib/libroothide.dylib`
- **[b]** 主可执行文件定义了 `jbroot` / `rootfs` / `jbrand` 符号（`nm`，非未定义）
- **[c]** entitlements 含四个必需键（`codesign -d --entitlements :-` 或 `ldid -e`）
- **[d]** Debug 额外含 `get-task-allow`
- **[e]** pbxproj 中 app target 不再有 `-lroothide`
- **[f]** `RoothideCompat.m` 存在且未直接 `#include/#import <roothide.h>`

通过时最后一行打印 `ALL CHECKS PASSED`；否则打印失败数量并以非零退出。

> 说明：脚本在设备构建时额外传入 `ENABLE_DEBUG_DYLIB=NO`。Debug 默认会把真实代码拆到
> `keyChainTools.debug.dylib`，使“主可执行文件”变成不含真实链接关系的空壳；关闭拆分后
> 主可执行文件即真实镜像，`otool`/`nm`/`codesign` 检查才有意义。
>
> 在尚未合并全部修复的分支上脚本会失败，这是预期结果。

### 4.2 手动检查

```sh
APP=build/VerifyDD/Build/Products/Release-iphoneos/keyChainTools.app
EXE="$APP/keyChainTools"          # 用 `plutil -extract CFBundleExecutable raw -o - "$APP/Info.plist"` 确认名字

# a. 不应出现 jbroot 硬链接
otool -L "$EXE" | grep libroothide.dylib && echo "BAD: still linked"

# b. 应能看到已定义的 jbroot/rootfs/jbrand 符号
nm -gU "$EXE" | grep -E 'jbroot|rootfs|jbrand'

# c/d. 查看已签入的 entitlements
codesign -d --entitlements :- "$EXE"
ldid -e "$EXE"
```

---

## 5. 故障排查

如果 App 仍然崩溃：

1. 在 Console.app 过滤 **`[RoothideCompat]`** 日志，确认选中的 backend 与错误信息。
2. 确认设备属于 **RootHide** 或 **Dopamine rootless（`/var/jb`）**；其他越狱不受支持。
3. 确认 `ldid` 已安装且构建日志中 `Scripts/ldid-sign.sh` 执行成功、无报错。
4. 确认 entitlements **真的签进了主可执行文件**：对最终 `.app` 内的 main executable
   执行 `codesign -d --entitlements :-` / `ldid -e`，应能看到第 1.2 节的键。
5. 如果在 **Release** 下报符号缺失：链接器可能 dead-strip 了未被引用的
   `jbroot/rootfs/jbrand`，请确保兼容层被实际引用或对符号加 `__attribute__((used))`。
6. 若安装阶段失败，多半是签名/安装环境问题（见第 2 节第 3 点），先解决安装再谈运行。
