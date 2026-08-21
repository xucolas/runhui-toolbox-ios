# 润辉工具箱 iOS 版

基于 Swift + WKWebView 的原生壳应用，加载 `https://tool.quartzpacific.com.cn/`，与 Android 版（Kotlin WebView）保持同一套网页与 JS 桥接（`window.RunhuiApp`）。

工程已预置 **「云端一键构建未签名 IPA」** 能力，让没有 Mac、也不想买 Apple 开发者账号的人也能装到 iPhone。

## 工程结构

```
RunhuiToolboxIOS.xcodeproj         Xcode 工程
RunhuiToolboxIOS/
├── AppDelegate.swift             应用入口
├── SceneDelegate.swift           窗口/场景管理
├── ViewController.swift          WKWebView 壳（核心）
├── Info.plist                   权限与配置
├── Assets.xcassets/              图标、启动色（含全套 AppIcon）
└── Base.lproj/LaunchScreen.storyboard  启动屏
build_unsigned_ipa.sh             本地/CI 通用：关闭签名编译 IPA
.github/workflows/build-ios.yml   GitHub 免费 macOS 机器自动构建
```

---

## 方案 A：零成本（推荐，无需 Mac、无需付费账号）

适用：你没有 Mac，也不想花 $99/$299 买 Apple 开发者账号，只想把 App 装到自己/少量 iPhone 上。

原理：用 **GitHub 的免费 macOS 构建机器**在云端把工程编译成「未签名 IPA」，再用 **TrollStore（巨魔，永久安装）** 或 **AltStore（免费 Apple ID 自签）** 装到手机。整个流程不需要你拥有 Mac，也不需要付费账号。

### 第 1 步：把本文件夹作为 Git 仓库推到 GitHub

1. 注册/登录 GitHub（免费）。
2. 新建一个仓库（公开仓库 Mac 构建额度更充足；私有仓库每月也有免费 Mac 分钟，足够偶尔构建）。
3. 把这个 `RunhuiToolboxIOS` 文件夹的**全部内容**（含 `.github/`、`.xcodeproj`、`RunhuiToolboxIOS/`、`build_unsigned_ipa.sh`）作为仓库根推上去：

   ```bash
   git init
   git add .
   git commit -m "Runhui Toolbox iOS"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```

### 第 2 步：触发云端构建，下载 IPA

1. 进入仓库的 **Actions** 标签页，若提示「Enable workflows」先点启用。
2. 找到 **Build iOS Unsigned IPA** 工作流，点 **Run workflow** 手动触发（push 到 main 也会自动触发）。
3. 等几分钟（通常 3–8 分钟），状态变绿后点进去，在 **Artifacts** 里下载 `RunhuiToolboxIOS-unsigned-ipa`，解压得到 `RunhuiToolboxIOS-unsigned.ipa`。

### 第 3 步：在 iPhone 上安装

**方式一：TrollStore（巨魔，推荐——永久安装、不重签、无需账号）**
1. 在电脑上（Windows/Mac 均可，只需数据线）用 **TrollInstallerX** 给 iPhone 装好 TrollStore。
2. 把 `RunhuiToolboxIOS-unsigned.ipa` 传到 iPhone（AirDrop / 网盘 / 邮件均可）。
3. 用 iPhone 上的 TrollStore 打开该 IPA → 永久安装。

> 兼容：TrollStore 支持 iOS 14.0 – 16.6.1 等范围（具体以 TrollStore 官网 compatibility 表为准）。若你的系统版本过高不支持巨魔，改用下面的 AltStore。

**方式二：AltStore（免费 Apple ID 自签，7 天重签一次）**
1. 电脑上安装 **AltStore** 客户端，用你的**免费 Apple ID** 登录。
2. 把 IPA 用 AltStore「侧载」安装到 iPhone（需手机与电脑同一网络并信任）。
3. 每 7 天用 AltStore 重签一次（可设置自动重签）。

> 两种方式都能安装「未签名 IPA」，因为 TrollStore 利用 CoreTrust 漏洞绕过签名，AltStore 则用你的免费 Apple ID 重签。

---

## 方案 B：本地 Mac + Xcode（传统，需要 Mac）

1. 把 `RunhuiToolboxIOS` 文件夹拷到 Mac，双击 `RunhuiToolboxIOS.xcodeproj` 用 Xcode 15+ 打开。
2. 选择 `RunhuiToolboxIOS` target → **Signing & Capabilities**：勾选 Automatic，Team 选你的账号（个人免费账号即可真机调试）。
3. 选真机，⌘R 运行；归档发布选 **Product → Archive**。
4. 若只想生成未签名 IPA，在终端运行：`./build_unsigned_ipa.sh`，得到 `RunhuiToolboxIOS-unsigned.ipa`。

---

## 已实现能力

- WKWebView 加载线上站点，网络不可达时显示错误页并重试。
- 注入 `window.RunhuiApp` 桥接对象，与 Android 接口一致：
  - `getAppVersion()` → 返回应用版本
  - `showToast(msg)`
  - `openExternal(url)` → 调用系统打开外部链接
  - `shareText(title, text)` → 系统分享面板
- 进度条、边缘滑动返回手势。
- 相机/麦克风权限描述（录屏、WebRTC 等网页功能使用）。
- 文件下载交给系统浏览器处理。
- JS 弹窗（alert/confirm/prompt）原生接管。

## 离线资源（可选）

Android 版会把站点打包进 `assets/www` 作离线兜底。iOS 若要同样支持：
1. 将网站根目录（含 `index.html`、`js/`、`css/` 等）拷贝为 `RunhuiToolboxIOS/www/`。
2. 在 Xcode 中以 **folder reference（蓝色文件夹）** 方式加入该目录，使其进入 App Bundle。
3. `ViewController.locateOfflineBundle()` 会自动定位 `www/index.html` 用作离线兜底。

> 当前工程默认线上优先；未附带离线资源，便于首次打包验证。

## 与 Android 版对应

| 项 | Android | iOS |
|----|---------|-----|
| 语言/框架 | Kotlin + WebView | Swift + WKWebView |
| 包名/BundleId | com.quartzpacific.runhuitoolbox | com.quartzpacific.runhuitoolbox |
| JS 桥接 | window.RunhuiApp | window.RunhuiApp |
| 最小系统 | API 24 | iOS 13 |
| 版本 | 1.0.1 | 1.0.1 |

## 说明与提醒

- 本「未签名 IPA + 巨魔/AltStore」方案**不走 App Store**，适合自用/小范围分发；若要公开上架，仍需付费 Apple 开发者账号并完成签名与上架审核。
- 若包含账号体系，上架前需在 App Store 隐私与「Sign in with Apple」等合规要求下核对；站点已含 `account-delete.html` 注销入口。
