<p align="center">
  <img src="macos/Runner/Assets.xcassets/AppIcon.appiconset/icon-128.png" width="96" alt="蓝色波形和 xlog 标识">
</p>

# XlogDecoder

XlogDecoder 是一款适用于 macOS 和 Windows 的腾讯 Mars Xlog 日志解码工具，支持拖拽批量解码、按天查看历史记录，并可自动用首选编辑器打开解码结果。

## 下载与安装

在 [GitHub Releases](https://github.com/lxlfpeng/XlogDecoder/releases/latest) 下载对应平台的安装包和同名 `.sha256` 校验文件。版本变化见[更新日志](CHANGELOG.md)。

| 平台 | 文件 | 安装方式 |
| --- | --- | --- |
| macOS 12 及以上，Apple Silicon 和 Intel | `*-macos-universal.dmg` | 打开镜像，将 XlogDecoder 拖到“应用程序” |
| Windows 10 及以上，x64 | `*-windows-x64-setup.exe` | 按提示安装到当前用户目录，可选择创建桌面快捷方式 |
| Windows x64 免安装版 | `*-windows-x64.zip` | 完整解压后运行 `XlogDecoder.exe`，保留同目录下的解码器、DLL 和 data 目录 |

默认构建的 macOS 应用使用 Ad Hoc 签名，未经 Apple 公证。Windows 安装包未配置代码签名。系统可能提示来源未知或阻止运行。请核对下载来源和 SHA-256，遵循设备的安全策略。

## 界面预览

拖入文件或文件夹后，可按天查看任务、筛选失败项，或直接用首选编辑器打开解码结果。截图中的文件名和任务均为示例。

![批量解码与按天分组的任务列表](docs/images/tasks.png)

| 设置 | 关于 |
| --- | --- |
| ![设置首选编辑器和自动打开方式](docs/images/settings.png) | ![深色模式下的版本与构建号](docs/images/about.png) |

点击窗口右上角的“关于”可查看当前版本和构建号、前往项目主页、查看已发布版本或反馈问题。按 `Esc` 返回上一页。

## 检查更新

- 在“设置 → 软件更新”中可以查看当前版本。点击这里或“关于”页面的“检查更新”，可查看最新正式版及更新日志。如果有新版本，点击“立即下载”会用系统浏览器打开 macOS 通用版 DMG 或 Windows x64 安装版 EXE。安装由你手动完成。
- “设置 → 软件更新 → 自动检查更新”默认开启。应用启动、恢复到前台或跨过午夜时，按本地日期每天最多自动检查一次。后台检查失败时不会弹窗，可以随时手动重试。
- 点击“稍后”或按 `Esc` 关闭提示。点击“跳过此版本”只会关闭该版本的自动提醒。即使关闭自动检查或跳过版本，也能手动检查。
- 检查更新只向 GitHub 请求公开的版本信息，不会上传日志、私钥或文件路径。GitHub API 限流时，应用会通过最新发布页核对标签并读取对应的更新日志。找不到匹配的安装包时，可从提示中进入该版本的发布页。

## 解码和输出

点击拖放区选择文件，或点击“选择文件夹”批量添加。也可直接把 `.xlog` 文件和文件夹拖入主界面。文件夹只扫描第一层，跳过其中的符号链接。勾选“加密日志”时，需要填写与写入端匹配的 64 位十六进制私钥。

结果默认写入下载目录下的 `XlogOutput`。点击底部的“更改”可选择其他目录，在设置页中可以恢复默认目录。更改只影响新添加和重试的任务。点击“打开目录”查看当前输出目录，点击成功任务的“定位文件”可找到该任务的输出。

例如，`app.xlog` 解码为 `app.xlog.log`，同名文件依次保存为 `app.xlog_1.log`、`app.xlog_2.log`。解码时先在输出目录的隐藏子目录 `.xlogdecoder-*` 中写入临时文件，成功后重命名到最终路径。失败或取消会清理临时文件。强制结束进程、断电或磁盘无法写入时可能残留未完成的明文日志。

批量任务串行运行，任务列表上方显示进度。添加新文件时，列表会退出“仅看失败”，展开当天记录并滚动到最新任务。点击“取消全部”会停止当前解码、清理未完成的输出并跳过等待中的任务。解码结束后，可点击“仅看失败”查看错误原因，调整私钥或输出目录后再重试。提示找不到源文件时，可将文件恢复到原路径后重试。

## 解码历史

- 任务按创建时的本地日期分组，每天的任务从新到旧排列，时间以 `HH:mm` 显示。同一次添加的文件保持原有顺序。今天默认展开，历史日期默认折叠，点击日期栏可展开或折叠。
- “仅看失败”会展开含失败项的日期。“重试失败项”使用当前设置重试所有失败记录，保留原来的日期和时间。
- 右键点击成功记录，选择“重命名”可在原目录内修改解码结果的文件名。应用会自动补上 `.log` 后缀，同步更新列表名称和历史路径，保留原始 `.xlog` 文件。遇到同名文件时会提示换名。
- 右键点击成功、失败或已取消的记录，选择“删除该条记录”。确认后只移除选中的记录，保留源文件和解码结果。
- “清除当天记录”移除该日记录。筛选时，“清除当天失败项”只移除该日的失败记录。“清空记录”会移除所有日期的记录，筛选时显示为“清空全部记录”，包括隐藏的记录。
- 清除前会显示确认弹窗，列出范围和数量。默认选中“取消”，可按 `Esc` 取消。若确认期间待清除的记录发生变化，应用会保留记录并提示重新确认。确认后无法恢复记录，源文件和解码结果都会保留。
- 历史记录保存在本机，只包含输入和输出路径、任务创建时间、状态及是否已重命名。重启时不会自动解码或打开历史文件，未完成的任务显示为“已取消”。

## 打开解码结果

- 成功任务的打开按钮随首选程序变化。选择系统默认时显示“打开文件”，选择 Cursor 时显示“用 Cursor 打开”。点击按钮或双击文件名即可用首选程序查看生成的 `.log` 文件。
- 右键点击成功任务，展开“打开方式”可临时选用其他程序，勾号标记当前首选程序。选择“其他应用…”可临时指定一个应用。这些操作不会更改首选程序或自动打开设置。右键菜单也提供“定位文件”和“复制文件路径”。
- 在“设置 → 打开解码结果”中选择系统默认、VS Code、Cursor、Sublime Text 或自定义程序。自定义程序在 macOS 上选择 `.app`，在 Windows 上选择 `.exe`。选择只对 XlogDecoder 生效。macOS 通过应用标识符查找 VS Code，无需安装 `code` 命令。

自动打开默认关闭。“仅单个文件”只在本次解码或重试包含一个文件且成功时打开结果。“包括批量”会在每批结束后打开该批的所有成功结果。取消批次不会触发自动打开。打开程序失败不会改变解码状态，仍可在输出目录中找到结果。

## 外观与操作

右上角的“设置”可切换跟随系统、浅色和深色，应用会记住选择。进入设置不会中断解码。主窗口支持调整大小，最小为 760 × 600。

| 操作 | macOS | Windows |
| --- | --- | --- |
| 选择文件 | `⌘ O` | `Ctrl O` |
| 打开设置 | `⌘ ,` | `Ctrl ,` |
| 返回上一页 | `Esc` | `Esc` |

## 私钥和本地设置

macOS 版的 Bundle ID 为 `com.lxlfpeng.xlogdecoder`。应用通过 `flutter_secure_storage` 保存私钥，macOS 使用登录钥匙串。输入完整的 64 位十六进制私钥后自动保存，清空输入框可删除保存的私钥，删除后会回读确认。外观、加密开关、输出目录、打开偏好和解码历史使用 `SharedPreferences`。

如果本地偏好设置中已有私钥，应用会尝试将其迁移到安全存储。验证失败或两处私钥不一致时，应用会保留原值并显示提示，优先使用安全存储中的私钥。解码时，应用通过进程参数将私钥传给 Rust 解码器，有权限读取进程参数的本地程序可能看到该私钥。点击“复制”会将私钥写入系统剪贴板。

## 开发与测试

- `lib/app/bindings/` 负责 GetX 依赖注册，应用根节点的 `GetBuilder` 管理控制器生命周期。
- `lib/app/controllers/` 和 `lib/app/models/` 管理解码队列、任务状态和设置。主题、拖放区和加密开关使用 `Obx`，任务行、进度和输出目录使用带 ID 的 `GetBuilder`。
- `lib/app/views/` 和 `lib/app/widgets/` 负责窗口、设置页、拖放区、任务行和底栏。
- `lib/services/` 封装文件选择、输出文件管理、持久化和 Rust 进程调用。
- 图片放在 `assets/images/`。Xcode 和 CMake 分别从 `assets/binaries/macos/` 和 `assets/binaries/windows/` 复制对应解码器到主程序旁。
- 在项目根目录执行 `flutter analyze` 和 `flutter test`。解码测试会生成临时日志，调用当前平台的 Rust 解码器。设置测试使用模拟存储。

### 本地运行

构建流程使用 Flutter 3.10.5（Dart 3.0.5）。在项目根目录运行对应平台的命令，Flutter 会获取依赖并在 macOS 上安装 Pods。

| 平台 | 开发环境 | 启动命令 |
| --- | --- | --- |
| macOS | Xcode、CocoaPods | `flutter run -d macos` |
| Windows | Visual Studio 2022，安装“使用 C++ 的桌面开发”工作负载 | `flutter run -d windows` |

macOS 本地构建无需配置 Apple 开发者团队。已在 Xcode 27.2 和 CocoaPods 1.16.2 下验证。遇到 Flutter 3.10.5 与 Xcode 的多架构 `lipo` 校验兼容问题时，构建步骤会先用内置解码器探测，仅在系统默认工具失败且 Command Line Tools 版本通过时切换。

### 制作安装包

所有安装包和校验文件都输出到 `release_app/`。两个平台均从 `pubspec.yaml` 的 `version` 读取版本和构建号。

- **macOS** 需要 Python 3 和 pip。运行 `bash tool/build_macos.sh`，脚本在 `build/` 下创建独立的 Python 环境并安装 dmgbuild，构建通用应用后生成 DMG。脚本会校验镜像、只读挂载，检查应用签名、版本、架构和应用程序目录链接。
- **Windows** 需要 Inno Setup 6.3 或更高版本和 Visual Studio x64 C++ 运行库。使用 PowerShell 在项目根目录运行 `./tool/build_windows.ps1`，生成当前用户安装包与免安装 ZIP。若 Inno Setup 位于非默认位置，请将 `ISCC.exe` 所在目录加入 PATH。
- **更新图标** 时替换 `assets/images/app_icon.png`（1024 × 1024 透明 PNG），在 macOS 上运行 `ruby tool/icons.rb`，一并提交生成的 macOS 图标集和 Windows ICO。

### GitHub Actions 发布

向 `main` 推送、提交以 `main` 为目标的 PR 或手动运行 [Desktop builds](.github/workflows/main.yml) 时，工作流在 macOS 和 Windows 上执行静态检查、测试和打包，并将产物上传到本次运行的 Artifacts。Windows 任务还会验证静默安装、程序启动、卸载和免安装包内容。

发布时先更新 `pubspec.yaml` 中的版本与构建号，再在 `CHANGELOG.md` 顶部按现有格式写入本版变更并提交。推送与版本严格一致的标签才会创建 GitHub Release。例如 `1.0.1+2` 对应 `v1.0.1`，可用 `dart tool/version.dart v1.0.1` 在本地检查。两个平台的构建和产物校验全部通过后，工作流才会发布 DMG、安装 EXE、ZIP 和三个校验文件。仅发布任务使用仓库写入权限。

## 参考与致谢

感谢以下项目的作者和贡献者分享代码与实践经验。

- [JerryFans/mars_xlog_decoder_gui](https://github.com/JerryFans/mars_xlog_decoder_gui) 是一款用 Flutter 开发的腾讯 Mars Xlog 桌面解码工具。XlogDecoder 在此基础上重构而来。
- [suyulin/mxlogger_analyzer_rust](https://github.com/suyulin/mxlogger_analyzer_rust) 展示了如何用 Rust 解析 MXLogger 二进制日志，为跨平台日志处理提供了参考。也特别感谢 [@suyulin](https://github.com/suyulin) 为原版 Mars Xlog 工具贡献 Rust 解码器。
