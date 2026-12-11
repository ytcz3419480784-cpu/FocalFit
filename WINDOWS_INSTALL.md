# Windows + iPhone 17 Pro 安装说明

iPhone 不能直接运行 `.xcodeproj`。原生 App 必须先由 macOS 上的 Xcode 编译并签名。

没有 Mac 时，最省钱的路线是：

1. GitHub Actions 的 macOS 云端机器把工程编译成未签名 IPA；
2. Windows 上的 Sideloadly 用你的 Apple ID 完成签名；
3. 通过 USB-C 数据线安装到 iPhone 17 Pro。

## 第一步：用 GitHub Actions 生成 IPA

1. 创建一个 GitHub 仓库，可以设为 Public，公开仓库的 macOS Actions 分钟通常免费。
2. 上传整个 `FocalFit` 目录。必须保留 `.github/workflows/build-unsigned-ipa.yml`。
3. 打开仓库的 **Actions** 页面。
4. 选择 **Build unsigned iOS IPA**，点击 **Run workflow**。
5. 等构建完成后，进入这次运行记录，在页面底部下载 `FocalFit-unsigned-ipa`。
6. 解压下载文件，得到 `FocalFit-unsigned.ipa`。

如果仓库根目录下多套了一层 `FocalFit` 文件夹，需要把 `FocalFit.xcodeproj`、`FocalFit` 源码目录和 `.github` 目录一起放在仓库根目录，否则工作流找不到工程。

## 第二步：Windows 准备

安装以下两个工具：

- **Apple Devices**：Microsoft Store 搜索并安装。
- **Sideloadly**：从 Sideloadly 官网下载安装。

iPhone 17 Pro 需要用支持数据传输的 USB-C 线连接，不能使用只供电的线。

连接后：

1. iPhone 弹出“要信任此电脑吗”时，点击“信任”并输入锁屏密码。
2. 如果 Windows 没有识别 iPhone，先打开 Apple Devices 确认设备能显示。

## 第三步：打开开发者模式

在 iPhone 上进入：

```text
设置 → 隐私与安全性 → 开发者模式
```

打开开发者模式，按提示重启 iPhone，重启后再次确认开启。

## 第四步：用 Sideloadly 安装

1. 打开 Sideloadly。
2. 确认顶部已经识别到 iPhone 17 Pro。
3. 把 `FocalFit-unsigned.ipa` 拖入 IPA 区域。
4. 在 Apple ID 一栏输入你的 Apple ID。
5. 点击 Start。
6. 如果出现双重认证提示，在 iPhone 上确认，并让 Sideloadly 完成登录。
7. 等待上传和签名完成。

## 第五步：信任开发者证书

如果首次打开 App 提示“不受信任的开发者”，进入：

```text
设置 → 通用 → VPN 与设备管理 → 开发者 App
```

选择与你的 Apple ID 对应的开发者证书，点击“信任”。

然后返回桌面打开 `FocalFit` / “镜头感”，允许相机权限。

## 免费 Apple ID 的限制

使用免费 Apple ID 签名时：

- App 通常只有 **7 天有效期**；
- 一台设备同时最多保留少量自签名 App；
- 过期后 App 打不开，需要用 Sideloadly 重新签名安装；
- 不需要付费 Apple Developer Program。

如果你有付费 Apple Developer Program，可以改用 TestFlight、Ad Hoc 或开发证书分发。TestFlight 安装更方便，但需要付费账号并完成 App Store Connect 配置。

## 常见问题

### GitHub Actions 失败，提示找不到 FocalFit.xcodeproj

检查仓库根目录，确保 `FocalFit.xcodeproj` 就在根目录，不要只上传外层 zip。

### Sideloadly 找不到设备

换一根支持数据传输的 USB-C 线，重新安装 Apple Devices，并在 iPhone 上重新选择“信任此电脑”。

### 安装成功但无法启动

先确认开发者模式已开启，再到“VPN 与设备管理”里信任开发者证书。仍失败时，重新运行 Sideloadly，并确保 IPA 与 Apple ID 都能正常使用。

### App 七天以后打不开

这是免费签名过期，不是代码问题。重新执行一次 Sideloadly 签名安装即可。
