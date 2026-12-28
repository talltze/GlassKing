# 玻璃大王（GlassKing）

> Liquid Glass for iOS & iPadOS · 原生 26 液态玻璃交互界面 · GPL-3.0

- **GitHub 仓库**：https://github.com/talltze/GlassKing
- **最新版本下载（Releases）**：https://github.com/talltze/GlassKing/releases/latest
- **CoolApk主页**：[@温度不迷茫](http://www.coolapk.com/u/1514409)（http://www.coolapk.com/u/1514409）

## 简介

**玻璃大王（GlassKing）** 汇聚 GitHub 开源社区多位开发者的 iOS / iPadOS 数据层液态玻璃开关实现，取各家精华、补齐短板、修复已知问题，并以 **Apple iOS / iPadOS 26 原生 SwiftUI Liquid Glass API**（`GlassEffectContainer` 融合、`.glassEffect(.regular.interactive())` 折射弹性、`.glassEffectID` 几何形变转场与实时可交互底栏预览）全新设计。

所有配置均仅在本地完成修改，**不注入、不重签目标 App、不越狱、不收集或上传任何个人与账号数据**，首次修改自动留存基线备份，失败自动回滚。

## 全量收录 17 款独立模块

| 分类 | 应用 | 包名 (Bundle ID) | 核心亮点 | 主要技术来源 / 原作者 |
|---|---|---|---|---|
| **社交** | 微信 | `com.tencent.xin` | 多账号 mmexpt 缓存写入与防回写锁定 | WCLab (`huami1314`) · WCDuoGlass (`PIE-xu`) · GlassForSlabs (`VincentGan260`) |
| | 企业微信 | `com.tencent.ww` | `MMappedKV` 跳过 Solarium 旧外观回退 | GlassForSlabs (`VincentGan260`) |
| | QQ | `com.tencent.mqq` | 按 QQ 号写偏好 + 兼容旧版 MMKV | WCDuoGlass (`PIE-xu`) · GlassAssistant (`ssdsl0126`) · GlassForSlabs |
| | Instagram | `com.burbn.instagram` | 多账号独立设置 · 系统原生样式 2 / 自制样式 1 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | Facebook | `com.facebook.Facebook` | 共享 AppGroup 组 `80843` 参数 `0 / 139` 精细合并 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | **Messenger** | `com.facebook.Messenger` | 共享 AppGroup 组 `102680` 参数 `176` 精细合并与回滚 | GlassAssistant 2.1.0 (`ssdsl0126`) |
| **社区** | **X (Twitter)** | `com.atebits.Tweetie2` | 多账号选择 + **7 项液态玻璃灰度自由勾选** + 官方高光直切 | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs |
| | 小红书 | `com.xingin.discover` | 直板优化版 / 全局版双模式 + 断网安全引导（iOS 27.1+） | RedGlassSwitch (`anothermio-pixel`) · GlassForSlabs · LiquidGlassHelper (`zhosix`) |
| | 微博 | `com.sina.weibo` | WBAB2 多版本字典 + 反向拦截键闭环 + 清理版本失效项 | WBDuoGlass (`QQ1828848182`) · LiquidGlassHelper (`zhosix`) · GlassForSlabs |
| **视频** | **TikTok（国际版）** | `com.zhiliaoapp.musically` | 3 记录事务 + 零登记索引 + bplist/ttzip(zstd) + **独立防还原触发器开关** | GlassAssistant 2.1.0 (`ssdsl0126`) · GlassForSlabs · LiquidGlassHelper (`zhosix`) |
| | **TikTok（亚太版）** | `com.ss.iphone.ugc.Ame` | 与国际版双包名独立隔离，事务自动兼容防还原触发器（彻底修复 `not an error`） | 同上 |
| | 哔哩哔哩（国内版） | `tv.danmaku.bilianime` | 自适应底栏与机型数组结构校验回滚 | Bilibili-GlassHelper · GlassAssistant · GlassForSlabs |
| | bilibili（国际版） | `com.bilibili.inter` | 国际版独立适配、独立备份 | 同上 |
| | YouTube | `com.google.ios.youtube` | ColdConfig Protobuf 精确替换播放器玻璃实验标志 | GlassForSlabs v2.2 (`VincentGan260`) |
| **生活** | 淘宝 | `com.taobao.taobao4iphone` | `orange_storage` 6 键联动开启系统玻璃底栏 | GlassAssistant · GlassForSlabs |
| | 京东 | `com.360buy.jdmobile` | 主题 + 灰度（仅锁灰度文件）+ 偏好三处同步 | GlassAssistant · GlassForSlabs |
| | 大众点评 | `com.dianping.dpscope` | Halo 补丁 + 冻结与解冻还原 | DP-GlassHelper · GlassForSlabs |

## 特性亮点

- **底层双通道 + 免 iCloud 兜底**：优先 `hotd0g`（`lostfnm`）并整合 `ForceDuoApp 2.1`（`34306`）的本地 `Documents/.carrier` 自动兜底载体，无 iCloud 云盘也可尝试工作；同时保留 `worse_query`（`forcequitOS`）回退通道。
- **双包名 TikTok + 独立防还原保护**：国际版（`TikTokGlobal`）与亚太版（`TikTokAme`）独立备份隔离，均支持一键开关 SQLite 防还原触发器，且修改配置时自动在事务内安全解除/恢复触发器。
- **X 7 项液态玻璃灰度自由组合**：支持按多账号逐项自由勾选 7 项液态玻璃特性及本机底栏高光偏好，同时支持一键全选与无损还原。
- **系统级 Solarium 液态玻璃实验室**：基于 `hotd0g` 读写全局系统偏好并刷新 `cfprefsd`（参考 `Facet` / `Samae` / `plug`），提供实时微缩预览卡片与一键情景预设，支持强开旧版 SDK 或开发者拒适配 App 的标准控件液态玻璃，并提供桌面高光去亮边、关闭外圈折射与 HDR 反光、去透明阴影及高光/边框透明度与线宽精细滑块。
- **原生 iOS / iPadOS 26 液态玻璃三标签底栏与低功耗渲染**：采用原生悬浮液态玻璃三标签底栏（`应用` / `系统` / `设置`），全套 iPhone / iPad 通用适配、苹果晴空蓝「玻璃奶蛙」图标、4 套可切换静态 GPU 零模糊极光氛围色调（静止自动降频待机不发热）、分类玻璃滑动胶囊、可交互微型液态玻璃底栏预览与批量一键启用/关闭停靠栏。
- **自动与手动检查更新**：启动时静默检测 GitHub Releases 新版本并在首页弹出液态玻璃提醒条，支持设置页一键检查更新、查看更新日志并直链下载最新 `GlassKing.ipa`。
- **完备备份与诊断**：本机 `Documents/Backups` + iCloud 云盘镜像 + `.gkbackup`（兼容 `.zbbackup`）备份包导出导入 + 一键诊断错误报告导出。

## 下载与重签安装

1. 直接前往 [**Releases 页面**](https://github.com/talltze/GlassKing/releases/latest) 免登录下载最新的 `GlassKing.ipa`（本仓库亦配置了 GitHub Actions `.github/workflows/ci.yml`，在 `macos-26-intel` 下自动编译并支持 `v*` 标签自动发版）。
2. 使用 SideStore、LiveContainer 或个人 / 企业证书重签安装，**保持权限（Entitlements）默认留空**即可。
3. 适配 **iOS、iPadOS 26.0 及以上系统**（iPhone / iPad 原生通用）。操作目标应用前请先从多任务后台彻底划掉目标 App，开启或还原后再重新打开。

## 开源许可与致谢

感谢所有开源社区开发者的研究与代码贡献。本项目以 **GNU General Public License v3.0 (GPL-3.0)** 免费开源发布，完整上游署名与许可说明见 [LICENSE](LICENSE) 及 [Resources/OpenSourceNotice.txt](Resources/OpenSourceNotice.txt)。
