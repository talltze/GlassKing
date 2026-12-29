<div align="center">

<img src="Resources/AppLogo.png" width="112" height="112" alt="玻璃大王 GlassKing 图标" />

# 玻璃大王 · GlassKing

**为 iOS / iPadOS 应用与系统解锁原生液态玻璃体验**  
纯本地配置 · 零注入 · 零越狱 · 原生 iOS 26 液态玻璃交互界面

[![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20iPadOS%2026%2B-0A84FF?style=flat-square&logo=apple)](https://github.com/talltze/GlassKing/releases/latest)
[![Release](https://img.shields.io/github/v/release/talltze/GlassKing?style=flat-square&color=34C759&label=Latest)](https://github.com/talltze/GlassKing/releases/latest)
[![License](https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square)](LICENSE)
[![CoolApk](https://img.shields.io/badge/CoolApk-%40%E6%B8%A9%E5%BA%A6%E4%B8%8D%E8%BF%B7%E8%8C%AB-11AB60?style=flat-square)](http://www.coolapk.com/u/1514409)

[下载最新 IPA](https://github.com/talltze/GlassKing/releases/latest) · [功能一览](#核心功能) · [支持应用列表](#支持应用列表17-款) · [安装与使用](#安装与使用) · [开源致谢](#开源致谢与许可)

</div>

---

## 项目简介

**玻璃大王（GlassKing）** 汇总并精修 GitHub 开源社区多位开发者的 iOS / iPadOS 数据层液态玻璃开关方案，在保留完整原作者署名的前提下补齐双包名适配、多账号自由组合、防还原触发器事务兼容与免 iCloud 兜底能力，并以 **Apple iOS / iPadOS 26 原生 SwiftUI Liquid Glass API** 全新打造。

所有开关均仅修改本机目标应用的本地配置文件：**不注入动态库、不重签目标 App、无需越狱、不收集或上传任何个人与账号数据**。首次修改自动留存原始基线，异常自动回滚，随时可一键还原。

---

## 核心功能

### 1. 「应用」页 — 多款应用统一液态玻璃控制台
- **原生液态玻璃三标签底栏**：采用 iOS / iPadOS 26 原生悬浮液态玻璃 `TabView`（`应用` / `系统` / `设置`），实时折射滚动内容，进入批量模式或二级详情页时自动隐藏底栏。
- **高效筛选与批量管理**：支持按分类（全部 / 社交 / 社区 / 视频 / 生活）玻璃胶囊筛选、名称与包名即时搜索、本机已装检测圆点提示，以及底部液态玻璃停靠栏一键批量开启 / 关闭。
- **应用专属增强控制**：
  - **TikTok 国际版 & 亚太版双包名独立隔离**：独立基线备份与配置同步，内置独立「防还原保护」开关，写入时自动事务解除并在成功后恢复防还原触发器。
  - **X（Twitter）7 项灰度自由组合**：支持识别本机全部已登录账号，逐项自由勾选 7 项液态玻璃特性与本机底栏高光偏好。
  - **小红书双模式**：提供「直板优化版」与「全局版」自由切换及断网安全引导（iOS 27.1+）。
  - **Instagram 多账号双样式**：支持按账号独立选择系统原生样式与自制样式。
- **实时可交互底栏预览**：每款应用详情页均内置对应的液态玻璃悬浮底栏动态预览，并折叠保留底层配置原理与原作者署名。

### 2. 「系统」页 — 系统级液态玻璃（Solarium）光学实验室
- **iOS 27 同图案明暗自适应实时预览**：内置浅色（暖钛灰）与深色（深曜石紫）像素级同构波形壁纸，随系统深浅模式零位移平滑切换；顶部居中原生「搜索」胶囊与「电话 / Safari / 信息 / 音乐」4 图标液态玻璃程序坞默认启用真实系统 `.glassEffect(.clear)` 光学折射，拨动开关或滑块即时反馈视觉变化。
- **情景预设与老 App 强开**：一键应用「强开老 App」「极简去亮边」「清空勾选」；支持跳过旧版 SDK 检查、覆盖开发者禁用液态玻璃标记与跳过硬件门控检查，让采用系统原生控件的旧版或未适配 App 也能呈现液态玻璃。
- **光学与桌面细节精调与权限自检**：支持去除 Dock / 文件夹 / 小组件 / 全局亮边高光、关闭外圈折射与 HDR 刺眼反光、去除透明玻璃阴影、扁平化主屏幕图标、锁屏玻璃控制，以及悬浮高光不透明度与非聚焦边框透明度 / 线宽滑块微调；采用 POSIX 原地写入并同步刷新双域偏好缓存（`cfprefsd`），自动探测 `com.apple.springboard.plist` 写权限并清晰标识「SpringBoard 可写 / 沙盒只读 / 需无沙盒」状态。
- **一键注销桌面（刷新 SpringBoard）**：内置基于 `NeoSpring` 的 WebKit 软注销按钮（带确认弹窗、取消按钮与超时兜底提示），修改系统偏好后可就地触发桌面刷新。

### 3. 「设置」页 — 全量液态玻璃化与完整数据保护
- **统一液态玻璃视觉 & 零发热渲染**：设置页与所有二级页面均融入静态 GPU 零模糊极光画布（支持「晴空冰蓝 / 极光薄荷 / 暖阳琥珀 / 纯净极简」4 套色调，切换即刻实时预览），静止自动降频，告别前台发热与异常耗电。
- **双通道沙盒与免 iCloud 兜底**：优先 `hotd0g` 通道并内置本地 `Documents/.carrier` 自动兜底载体（未开启 iCloud 云盘也可尝试连接），同时保留 `worse_query` 降级通道与 Token 缓存 / 实时诊断工具。
- **多重备份与恢复**：首次修改自动备份至 `Documents/Backups`，支持 iCloud 云盘自动镜像以及 `.gkbackup`（兼容 `.zbbackup`）备份包导出导入。
- **自动与手动检查更新**：启动时静默检查 GitHub Releases 新版本并在首页弹出液态玻璃提醒条，支持在设置页底部手动检查更新、查阅更新日志并直链下载最新 IPA。

---

## 支持应用列表（17 款）

| 分类 | 应用 | Bundle ID | 适配亮点 | 主要技术来源 / 原作者 |
|---|---|---|---|---|
| **社交** | 微信 | `com.tencent.xin` | 按账号开启 · 锁定防失效 | WCLab (`huami1314`) · WCDuoGlass (`PIE-xu`) · GlassForSlabs (`VincentGan260`) |
| | 企业微信 | `com.tencent.ww` | 启用系统原生液态玻璃外观 | GlassForSlabs (`VincentGan260`) |
| | QQ | `com.tencent.mqq` | 按 QQ 号独立开启 · 兼容多版本 | WCDuoGlass (`PIE-xu`) · GlassAssistant (`ssdsl0126`) · GlassForSlabs |
| | Instagram | `com.burbn.instagram` | 按账号开启 · 原生 / 自制双样式 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | Facebook | `com.facebook.Facebook` | 开启系统原生悬浮玻璃底栏 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | Messenger | `com.facebook.Messenger` | 开启悬浮底栏液态玻璃交互 | GlassAssistant 2.1.0 (`ssdsl0126`) |
| **社区** | X | `com.atebits.Tweetie2` | 多账号切换 · 7 项灰度自由组合 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | 小红书 | `com.xingin.discover` | 直板优化 / 全局 · iOS 27.1+ | RedGlassSwitch (`anothermio-pixel`) · GlassForSlabs · LiquidGlassHelper (`zhosix`) |
| | 微博 | `com.sina.weibo` | 支持多账号 · 自动防配置覆盖 | WBDuoGlass (`QQ1828848182`) · LiquidGlassHelper (`zhosix`) · GlassForSlabs |
| **视频** | TikTok（国际版） | `com.zhiliaoapp.musically` | 美/欧区适用 · 支持防还原保护 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs · LiquidGlassHelper (`zhosix`) |
| | TikTok（亚太版） | `com.ss.iphone.ugc.Ame` | 日/韩/东南亚/台区 · 支持防还原 | 同上 |
| | 哔哩哔哩 | `tv.danmaku.bilianime` | 开启自适应液态玻璃底栏 | Bilibili-GlassHelper · GlassAssistant · GlassForSlabs |
| | bilibili（国际版） | `com.bilibili.inter` | 海外版适配 · 自适应玻璃底栏 | 同上 |
| | YouTube | `com.google.ios.youtube` | 开启播放器与控制栏液态玻璃 | GlassForSlabs v2.2 (`VincentGan260`) |
| **生活** | 淘宝 | `com.taobao.taobao4iphone` | 开启系统原生液态玻璃底栏 | GlassAssistant · GlassForSlabs |
| | 京东 | `com.360buy.jdmobile` | 开启底部导航液态玻璃效果 | GlassAssistant · GlassForSlabs |
| | 大众点评 | `com.dianping.dpscope` | 开启首页液态玻璃底栏 · 防回写 | DP-GlassHelper · GlassForSlabs |

---

## 安装与使用

### 下载与重签
1. 前往 [**Releases 页面**](https://github.com/talltze/GlassKing/releases/latest) 免登录下载最新 `GlassKing.ipa`。
2. 使用 **SideStore**、**LiveContainer** 或个人 / 企业证书签名工具进行重签安装。
3. 重签时请**保持权限（Entitlements）默认留空**，无需额外勾选权限；默认保持 Bundle ID 为 `com.talltze.glassking`（如使用共享证书导致沙盒通道连接失败，将 Bundle ID 改为证书对应包名重新安装即可）。
4. 适配系统与设备：**iOS、iPadOS 26.0 及以上**（iPhone / iPad 原生通用）。

### 使用步骤
1. 先打开目标应用并登录进入首页，随后从多任务后台彻底上滑关闭。
2. 打开「玻璃大王」，在「应用」页选择目标应用并打开「液态玻璃」开关（TikTok 区分国际版与亚太版，开启后可按需开启「防还原保护」；小红书建议断网操作）。
3. 重新打开目标应用即可体验原生液态玻璃效果。
4. 如需为旧版或未适配 App 强开标准控件液态玻璃或精调桌面高光，请切换到底栏中间「系统」页操作，桌面 / 亮边调整需重启设备后生效。

---

## 从源码构建

本仓库提供纯命令行构建脚本 [scripts/build.sh](scripts/build.sh) 与 GitHub Actions 自动构建工作流 [.github/workflows/ci.yml](.github/workflows/ci.yml)：

```bash
chmod +x scripts/build.sh
GK_OUT=./GlassKing.ipa ./scripts/build.sh
```

- 依赖环境：macOS + Xcode（含 iOS 26 SDK）；脚本内置多核并行编译（ObjC / 异步 Zstd / SwiftUI），CI 工作流启用 `actions/cache` 缓存目标文件与模块缓存以缩短构建耗时。
- 推送 `v*` 标签或通过 `workflow_dispatch` 传入 `release_tag` 时，GitHub Actions 会自动在 `macos-26-intel` 上编译并发布附带 `GlassKing.ipa` 与 SHA-256 的 GitHub Release。

---

## 开源致谢与许可

感谢所有开源社区开发者的研究与代码贡献（完整署名、仓库链接与许可原文亦内置于应用内「设置 → 开源致谢与原作者列表」以及 [Resources/OpenSourceNotice.txt](Resources/OpenSourceNotice.txt)）：

- **[hotd0g](https://github.com/lostfnm/hotd0g)** — Simon Münch (`lostfnm`) · GPL-3.0-or-later
- **[worse_query](https://github.com/forcequitOS/worse_query)** — Taj C (`forcequitOS`) · GPL-3.0-or-later
- **[GlassAssistant](https://github.com/ssdsl0126/GlassAssistant)** — `ssdsl0126` · GPL-3.0-or-later
- **[GlassForSlabs](https://github.com/VincentGan260/GlassForSlabs)** — `VincentGan260` · GPL-3.0-or-later
- **[WCLab](https://github.com/huami1314/WCLab)** & **[Facet](https://github.com/huami1314/Facet)** — `huami1314` · GPL-3.0-only
- **[WCDuoGlass](https://github.com/PIE-xu/WCDuoGlass)** — `PIE-xu` · GPL-3.0-or-later
- **[WBDuoGlass](https://github.com/QQ1828848182/WBDuoGlass)** — `QQ1828848182` · GPL-3.0
- **[LiquidGlassHelper](https://github.com/zhosix/LiquidGlassHelper)** — `zhosix` · GPL-3.0
- **[RedGlassSwitch](https://github.com/anothermio-pixel/RedGlassSwitch-build-116)** — `anothermio-pixel` · GPL-3.0
- **[ForceDuoApp](https://github.com/34306/ForceDuoApp)** — `34306` · GPL-3.0
- **[Samae](https://github.com/Mikasa-san/Samae)** — `Mikasa-san` · GPL-3.0
- **[plug](https://github.com/cobradagoat/plug)** — `cobradagoat` · GPL-3.0
- **[NeoSpring](https://github.com/rooootdev/neospring)** — `rooootdev` / `neonmodder123` / `skadz108` · GPL-3.0
- **[Zstandard](https://github.com/facebook/zstd)** — Meta (`facebook/zstd`) · BSD-3-Clause

本项目基于 [**GNU General Public License v3.0 (GPL-3.0)**](LICENSE) 免费开源发布。所有目标应用的名称、图标与商标权利均归各自权利人所有。


## Contributors

- **[talltze](https://github.com/talltze)** — 项目维护与需求设计
- **[Gemini](https://github.com/apps/gemini-code-assist)**（`gemini-code-assist[bot]`）— AI 协同开发与测试

---

- **GitHub 仓库**：https://github.com/talltze/GlassKing
- **CoolApk 主页**：[@温度不迷茫](http://www.coolapk.com/u/1514409)（http://www.coolapk.com/u/1514409）
