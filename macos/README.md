# CamBar 开发指南

CamBar 用 Swift 和 AppKit 做菜单栏及窗口，用 VLCKit 播放摄像头画面。第一次接设备，先按[首页的 VLC 步骤](../README.md#先用-vlc-试一下摄像头)确认它能出画面。

## 从源码编译

在 macOS 14 或更新版本上下载源码。打开终端，在项目根目录运行下面的命令。已装好命令行工具时可以跳过第一行，重新编译前先退出 CamBar。

```bash
xcode-select --install
./macos/build.sh
open ./CamBar.app
```

第一行弹出安装窗口后，等安装完成再执行后两行。首次构建会下载并校验 VLCKit 3.7.3，生成的 `CamBar.app` 在项目根目录，已带播放器。脚本按当前 Mac 架构构建，并做临时签名。[VideoLAN 下载目录](https://download.videolan.org/pub/cocoapods/prod/)

## 想改哪儿，就从哪儿看

| 想改什么 | 从这里开始 |
| --- | --- |
| 摄像头地址、连接表单和本地配置 | [Camera.swift](Sources/Camera.swift) |
| 菜单栏入口、画质切换和预览窗口 | [App.swift](Sources/App.swift)、[Preview.swift](Sources/Preview.swift) |
| 视频播放和连接参数 | [Video.m](Sources/Video.m) |
| 云台接口和转动逻辑 | [ONVIF.swift](Sources/ONVIF.swift)、[Drive.swift](Sources/Drive.swift) |

例如，你的摄像头在 VLC 里用 `rtsp://192.0.2.10:8554/live` 才能播，就从 `Camera.swift` 的地址生成逻辑着手。云台是另一条连接，目前使用 `http://设备IP:2020/onvif/service`，按住方向时发送移动指令，松手时发送停止指令。只想看画面的话，可以先把播放跑通。[ONVIF 官方协议](https://github.com/onvif/specs)

## 用 AI 改成自己的版本

把源码目录交给能读本地文件的 AI 工具，或者把表里相关的文件发给豆包、DeepSeek 或 ChatGPT。提供型号、规格和脱敏后的地址格式，密码留在你自己的 Mac 上。

> 我想把 CamBar 接到【品牌＋型号】，VLC 已经能播放。去掉账号密码后的地址示例是【例如 `rtsp://192.0.2.10:8554/live`】。请先看 `macos/Sources/Camera.swift`、`Video.m` 和 `macos/build.sh`，用大白话告诉我现在哪一段决定端口和路径。请给出最小改动，保留现有的密码存储方式，再告诉我怎样编译成 `CamBar.app`、确认能出画面，以及关闭预览后能否停止拉流。

想改其他功能，可以把目标换成「在菜单里切换门口和客厅」或「把两个摄像头放在同一个窗口里」。验证时先分别确认每一路都能播，再试切换或同屏。
