# 星穹文库（Xingqiong Wenku）

一个自用的多书源小说阅读器，界面风格参考 Wenku8_Flutter 的奶白玻璃 / 立体书架视觉语言，代码为原创实现。

- 包名：`com.xingqiong.wenku`
- 框架：Flutter（`flutter pub` + Android，`flutter build apk --release` 出包）
- 定位：**自用 / 本地阅读**，不对外发行

> ⚠️ **免责声明**：本项目仅为学习与个人技术研究，不提供、不存储任何小说内容；内置书源仅为技术示例，内容版权归原作者所有，请支持正版。完整声明见 [DISCLAIMER.md](DISCLAIMER.md)。

## 下载

- **GitHub Releases**（APK）：<https://github.com/sora887/xiaoshuo/releases>
- 最新产物也在 Actions 的 Artifacts 里：<https://github.com/sora887/xiaoshuo/actions>

## 功能

- **多书源搜索**：内置「轻小说文库」「爱下电子书」，以及「笔趣阁 / 顶点 / 69书吧 / 新笔趣阁 / 全本小说 / 去读书 / 和图书 / 思路客」通用模板源；可一键启用 / 禁用、在线测试。
- **可换源 / 自定义规则源**：在线小说站点反爬严重、域名常换，所以把书源做成「URL 模板 + CSS 选择器」的可编辑规则源，随时改域名、改选择器，新增任意站点。
- **多域名自动容错**：一条规则可写多个域名（逗号分隔），App 会逐个尝试直到某个可用；选择器可写多个备选（`|` 分隔），搜索地址模板同理。
- **书源 JSON 导入**：支持导入「源阅读 / 阅读（Legado）」导出的书源文件，或直接粘贴 JSON 文本，规则 1:1 转换；依赖 JS 规则 / JSONPath / POST 搜索的源会自动跳过并说明原因。
- **本地导入**：支持 `.txt` / `.epub`，自动识别 UTF-8 / GBK 编码，自动分章。
- **下载整本**：下载站类源（如爱下电子书）可搜索 → 下载整本 → 自动导入本地。
- **阅读器**：上下滚动、字号 / 行距 / 段间距调节、章节目录、上一章 / 下一章、进度记忆。
- **5 套主题**：磨砂玻璃（默认）、羊皮纸、墨夜、护眼青、素白。
- **流式搜索**：本地书架 + 在线源并发检索，每个源实时显示「搜索中 / N 条 / 失败原因 / 超时」，单源失败不影响其它源，可一键重试；已知关站源（如 wenku8）自动跳过并标注。
- **自定义壁纸**：裁切填充 / 拉伸充满 / 强制拉伸 / 居中原始 / 平铺，磨砂模糊度可调。

## 目录结构

```
lib/
  main.dart                入口
  core/                    主题、全局状态、网络与文本工具
  models/                  书籍/章节/书源模型
  sources/                 内置源（wenku8、爱下）与本地导入
  pages/                   发现/书架/本地/我的/搜索/详情/阅读器/书源管理
  widgets/                 玻璃卡片、骨架屏、封面、空状态插画等
assets/icon/app_logo.png   应用内 Logo（可替换）
android/                   Android 脚手架
```

## 书源说明（重要）

在线小说站点普遍存在反爬、换域名、关站问题，**任何内置源都可能随时间失效**。本项目的做法：

1. 在「发现页」或「书源管理」里点每个源的开关即可启用 / 禁用。
2. 点「测试」用关键词 `斗破苍穹` 快速验证该源是否可用。
3. 「书源管理 → 新增规则源 / 编辑」可修改站点根地址、编码、以及搜索 / 目录 / 正文的 URL 模板与 CSS 选择器。
   - `{kw}` = 搜索词，`{bookUrl}` = 书籍链接，`{chapterUrl}` = 章节链接。
4. 本地导入 `.txt` / `.epub` 是**永远可靠**的阅读路径，不依赖任何站点。

## 构建

### 本地构建（需要 Flutter SDK + Android SDK）

```bash
flutter pub get
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

### GitHub Actions 自动出包（已配置）

推送到 `master` / `main` 或手动触发 `Build APK` 工作流，即可自动构建并在 **Actions → 产物（Artifacts）** 里下载 `xingqiong-wenku-apk`；推 `v*` 标签还会自动发布 **GitHub Release** 并附上 APK。

```bash
git tag v0.1.0 && git push origin v0.1.0   # 触发 Release
```

## 替换图标

- 应用内 Logo：替换 `assets/icon/app_logo.png`（建议 512×512 圆角 PNG）。
- Android 启动图标：替换 `android/app/src/main/res/mipmap-*/ic_launcher.png` 五档尺寸（48 / 72 / 96 / 144 / 192）。

## 版权与说明

- 本项目为自用工具，代码原创。
- 界面视觉语言（奶白底、胶囊底部导航、等距书架空状态等）参考 [Wenku8_Flutter](https://github.com/mikufoxxx/Wenku8_Flutter)（GPL-2.0），仅借鉴设计，未复制其代码。
- 内置书源的内容版权归原站点 / 作者所有，请仅用于个人学习与阅读，勿用于商业用途。
