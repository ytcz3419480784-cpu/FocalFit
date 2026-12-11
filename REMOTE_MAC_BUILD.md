# 不经过 GitHub：云端 Mac 编译路线

这条路线适合 GitHub 无法访问的情况。它不需要本地 Mac，也不需要付费 Apple Developer Program。

流程：

1. 在浏览器里租一台按小时计费的云端 Mac；
2. 把 `FocalFit-iOS.zip` 上传到云端 Mac；
3. 在云端 Mac 的终端运行编译脚本；
4. 下载生成的未签名 IPA；
5. 回到 Windows，用 Sideloadly 签名并安装到 iPhone。

## 第一步：租云端 Mac

可以使用 MacinCloud 或其他提供按小时 macOS 桌面的服务。选择正常的 macOS 桌面，不要选择只提供 Linux 的实例。

确认云端 Mac 已安装 Xcode。如果没有安装，请先在 App Store 安装 Xcode，并打开一次完成许可协议。

## 第二步：上传并解压工程

把 `FocalFit-iOS.zip` 上传到云端 Mac 的“下载”文件夹，然后解压。

解压后，应该能看到：

```text
FocalFit/
  FocalFit.xcodeproj/
  FocalFit/
  build-unsigned-ipa.sh
```

如果压缩包解压后多套了一层目录，进入包含 `FocalFit.xcodeproj` 的那一层。

## 第三步：在终端编译

打开“终端”，执行：

```bash
cd ~/Downloads/FocalFit
chmod +x build-unsigned-ipa.sh
./build-unsigned-ipa.sh
```

脚本会自动：

- 检查 Xcode；
- 编译 Release 版本；
- 关闭代码签名；
- 打包成 `FocalFit-unsigned.ipa`。

成功后，终端会显示类似：

```text
完成：/Users/你的用户名/Downloads/FocalFit/build/FocalFit-unsigned.ipa
```

## 第四步：下载 IPA

从云端 Mac 的 Finder 或文件下载功能，把：

```text
FocalFit/build/FocalFit-unsigned.ipa
```

下载到你的 Windows 电脑。

不要把 Apple ID 密码保存到云端 Mac 上。这里只编译未签名 IPA，签名在 Windows 本地完成。

## 第五步：用 Sideloadly 安装

在 Windows 上安装：

- Apple Devices；
- Sideloadly。

然后用支持数据传输的 USB-C 线连接 iPhone 17 Pro，信任电脑，开启 iPhone 的“开发者模式”，把 IPA 拖进 Sideloadly，输入 Apple ID 完成安装。

详细步骤见 [WINDOWS_INSTALL.md](WINDOWS_INSTALL.md)。

## 费用说明

云端 Mac 通常按小时或按套餐收费，具体价格以服务商页面为准。只做一次编译通常用不到很长时间，但上传、安装 Xcode 和下载 IPA 可能占用额外时间。

## 如果编译失败

把终端里的完整报错保存下来，重点看：

- 是否安装了完整 Xcode；
- 是否已经打开 Xcode 并同意许可协议；
- 是否进入了包含 `FocalFit.xcodeproj` 的目录；
- 云端 Mac 的 Xcode 是否支持工程当前的 iOS 版本。
