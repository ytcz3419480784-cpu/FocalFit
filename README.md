# FocalFit iPhone 实验版

这是一个原生 iPhone 相机实验，用来验证：

- 识别人脸轮廓和五官关键点；
- 判断脸型软分类；
- 输出保留一位小数的推荐倍率；
- 换算推荐倍率对应的等效焦距；
- 在 iPhone 后置多摄系统上应用推荐倍率。

## 运行方式

1. 在 Mac 上用 Xcode 15 或更高版本打开 `FocalFit.xcodeproj`。
2. 在 Target 的 Signing & Capabilities 中选择自己的开发团队。
3. 建议把 Bundle Identifier 改成唯一值，例如 `com.yourname.FocalFit`。
4. 使用 iOS 16 或更高版本的真机运行。模拟器没有摄像头，可以点右上角“示例”查看界面。
5. 首次启动时允许相机权限。

没有 Mac 时，可以参考 [WINDOWS_INSTALL.md](WINDOWS_INSTALL.md)：用 GitHub Actions 云端编译未签名 IPA，再用 Windows 上的 Sideloadly 安装到 iPhone。

如果 GitHub 访问受限，可以使用 [REMOTE_MAC_BUILD.md](REMOTE_MAC_BUILD.md)：在一台按小时计费的云端 Mac 上运行 `build-unsigned-ipa.sh`，下载 IPA 后回到 Windows 签名安装。

## 当前实现

- 相机：AVFoundation
- 人脸关键点：Vision `VNDetectFaceLandmarksRequest`
- 推荐引擎：`RecommendationEngine.swift`
- 后置倍率：优先使用 iPhone 虚拟多摄设备，并把推荐值写入 `videoZoomFactor`
- 前置倍率：仅数字裁切，界面会明确提示
- 界面底部会显示用于调参的 2D 代理值：脸长宽比、下颌/颧骨、额头/颧骨、鼻部起伏、面中部起伏

推荐值以主摄 1× 为基准。例如：

```text
2.4×（≈58mm，主摄 1× = 24mm）
```

## 这是“初步实验”的原因

当前版本用 2D 人脸关键点计算“鼻部起伏”和“面中部起伏”的代理指标，不是真实毫米深度。它能验证交互、脸型分类和推荐逻辑，但不适合直接作为最终审美判断。

下一阶段可以把 `FaceAnalyzer.swift` 的输入替换为：

- ARKit Face Tracking 的 3D 人脸网格；
- iPhone TrueDepth 深度图；
- 后置 LiDAR 深度；
- 或者自己训练的轻量 3D 人脸拟合模型。

推荐权重和脸型阈值集中在 `RecommendationEngine.swift`，方便用样本快速调整。

## 当前限制

- 只处理画面中面积最大的一张脸。
- 脸型分类阈值尚未用真实样本校准，建议先收集 30～50 张正脸样本做人工标注。
- 没有加入拍照按钮和相册保存，当前重点是推荐效果。
- 前置摄像头无法改变真实透视，只能改变裁切范围。
- 不同 iPhone 的镜头组合、虚拟多摄切换点和基础焦距不完全相同，应用倍率时由系统完成镜头切换。

## 建议的下一步实验

1. 用同一批人脸拍摄 `1×`、推荐倍率、`2×`、`3×` 四组对比图。
2. 记录每次识别的脸型、关键特征和推荐倍率。
3. 让用户只做偏好选择，不给“美丑分”。
4. 用选择结果校准 `RecommendationEngine.swift` 中的基准焦距和修正权重。
5. 再加入 3D 深度，把“五官起伏代理值”替换成真实几何特征。
