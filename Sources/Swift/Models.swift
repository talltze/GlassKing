//
//  Models.swift
//  玻璃大王 —— 全部 17 款液态玻璃模块定义与统一状态管理
//

import SwiftUI

// MARK: - 分类与枚举

enum AppCategory: String, CaseIterable, Identifiable {
    case all = "全部"
    case social = "社交"
    case community = "社区"
    case media = "视频"
    case lifestyle = "生活"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .all: return "sparkles"
        case .social: return "bubble.left.and.bubble.right.fill"
        case .community: return "globe.asia.australia.fill"
        case .media: return "play.rectangle.fill"
        case .lifestyle: return "bag.fill"
        }
    }
}

enum ModuleKind: String, Hashable {
    case qq, wechat, wecom, x, jd, weibo, taobao, bili, dp, xhs, tiktok, facebook, messenger, instagram, youtube
}

enum ModuleAction {
    case inspect
    case enable
    case disable
    case restore

    var title: String {
        switch self {
        case .inspect: return "检查状态"
        case .enable: return "开启"
        case .disable: return "关闭"
        case .restore: return "还原"
        }
    }

    var isbAction: ISBAction {
        switch self {
        case .inspect: return .inspect
        case .enable: return .enable
        case .disable: return .disable
        case .restore: return .restore
        }
    }
}

// MARK: - 模块定义

struct AppModule: Identifiable, Hashable {
    let id: String
    let kind: ModuleKind
    let category: AppCategory
    let title: String
    let editionBadge: String?
    let subtitle: String
    let tag: String
    let detail: String
    let symbol: String
    let colors: [Color]
    let notes: [String]
    let credits: String
    let bundleID: String
    let previewTabs: [GKTabPreviewItem]

    static let allModules: [AppModule] = [
        AppModule(
            id: "wechat", kind: .wechat, category: .social, title: "微信", editionBadge: nil,
            subtitle: "按账号缓存开启 · 锁定防回写",
            tag: "熟悉的聊天，通透的新样式",
            detail: "整合 WCLab（huami1314）与 WCDuoGlass（PIE-xu）的微信实验缓存引擎，写入 clicfg_ios26_redesign_enabled；首次操作保存原始快照，开启后锁定缓存防微信写回，关闭时解锁并还原。",
            symbol: "message.fill",
            colors: [Color(red: 0.14, green: 0.80, blue: 0.40), Color(red: 0.04, green: 0.56, blue: 0.30)],
            notes: [
                "包名：com.tencent.xin（微信 8.0.81+）",
                "数据位置：Library/Caches/<账号哈希>/mmexpt（exptappkey.cache / exptappitem.cache）",
                "实验键：clicfg_ios26_redesign_enabled（液态玻璃界面）",
                "请先从多任务界面彻底划掉微信后再操作。"
            ],
            credits: "WCLab (huami1314) · WCDuoGlass (PIE-xu) · GlassForSlabs (VincentGan260)",
            bundleID: "com.tencent.xin",
            previewTabs: [
                .init(title: "微信", symbol: "message.fill"),
                .init(title: "通讯录", symbol: "person.2.fill"),
                .init(title: "发现", symbol: "safari.fill"),
                .init(title: "我", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "wecom", kind: .wecom, category: .social, title: "企业微信", editionBadge: "Solarium",
            subtitle: "关闭旧外观回退 · 保留原生玻璃",
            tag: "让工作沟通也通透轻盈",
            detail: "企业微信 5.0.16 默认会在非折叠屏启动时把 UIKit 的 Solarium 标志改回 0。本模块在 WeAppCoreSDK 的 MemoryMappedKV（Documents/MMappedKV/mmkv.default）末尾追加 WWKLegacyUIKitAppearanceForceEnabled = -1 并重算 .crc，不改变 mmap 文件尺寸。",
            symbol: "briefcase.fill",
            colors: [Color(red: 0.15, green: 0.52, blue: 0.98), Color(red: 0.06, green: 0.32, blue: 0.82)],
            notes: [
                "包名：com.tencent.ww（企业微信 5.0.16+）",
                "目标文件：Documents/MMappedKV/mmkv.default 与 mmkv.default.crc",
                "开关键：WWKLegacyUIKitAppearanceForceEnabled（-1 开启 / 1 回退）",
                "关闭/还原时仅在末尾追加关闭值，保留企业微信后续写入条目。"
            ],
            credits: "GlassForSlabs (VincentGan260)",
            bundleID: "com.tencent.ww",
            previewTabs: [
                .init(title: "消息", symbol: "message.fill"),
                .init(title: "邮件", symbol: "envelope.fill"),
                .init(title: "文档", symbol: "doc.text.fill"),
                .init(title: "工作台", symbol: "square.grid.2x2.fill")
            ]
        ),
        AppModule(
            id: "qq", kind: .qq, category: .social, title: "QQ", editionBadge: nil,
            subtitle: "按 QQ 号写入偏好 · 兼容旧版 MMKV",
            tag: "让日常交流多一点通透",
            detail: "按 QQ 号改写偏好 plist 的 qq_liquid_glass_enabled_<uin>（QQ 9.3.95+ NSUserDefaults 开关），并兼容双写旧版 MMKV 键；首次操作保存原始状态，还原时按账号恢复。",
            symbol: "bubble.left.and.bubble.right.fill",
            colors: [Color(red: 0.18, green: 0.72, blue: 0.98), Color(red: 0.10, green: 0.44, blue: 0.95)],
            notes: [
                "包名：com.tencent.mqq（QQ 9.3.95+）",
                "偏好文件：Library/Preferences/com.tencent.mqq.plist",
                "开关键：qq_liquid_glass_enabled_<uin> + 兼容 MMKV 键",
                "QQ 9.3.95 需 iOS 27 及以上、非 SE 机型；请先完全退出 QQ 再操作。"
            ],
            credits: "WCDuoGlass (PIE-xu) · GlassAssistant (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.tencent.mqq",
            previewTabs: [
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "频道", symbol: "sparkles"),
                .init(title: "联系人", symbol: "person.2.fill"),
                .init(title: "动态", symbol: "star.fill")
            ]
        ),
        AppModule(
            id: "tiktok", kind: .tiktok, category: .media, title: "TikTok", editionBadge: "国际版",
            subtitle: "美/欧区 · 事务同步 + 防还原触发器",
            tag: "让短视频底栏轻盈悬浮",
            detail: "针对 TikTok 国际版（com.zhiliaoapp.musically）的 TTKTabBarLiquidGlassConfig：在同一 SQLite 事务内同步 groupData、persistDataKey 与 settings 三条记录及辅助 chunk/__metadata，支持 bplist 与 ttzip(Zstd) 双封装、零登记索引兼容，以及独立的防还原 SQLite 触发器保护开关。",
            symbol: "music.note",
            colors: [Color(red: 0.10, green: 0.88, blue: 0.84), Color(red: 0.98, green: 0.16, blue: 0.34)],
            notes: [
                "包名：com.zhiliaoapp.musically（TikTok 美/欧国际版）",
                "数据库：Library/AWEStorage/UnifyStorage.sqlite（groupData / persistDataKey / settings）",
                "实验键：ttk_tabbar_liquid_glass_enabled、ttk_tabbar_non_fullscreen_liquid_glass_enabled",
                "独立基线备份：Documents/Backups/TikTokGlobal/<容器 UUID>/（与亚太版完全隔离）",
                "支持独立开启「防还原保护」触发器，写入时会自动事务解除并在成功后恢复。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126) · GlassForSlabs (VincentGan260) · LiquidGlassHelper (zhosix)",
            bundleID: "com.zhiliaoapp.musically",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "好友", symbol: "person.2.fill"),
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "我", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "tiktokAme", kind: .tiktok, category: .media, title: "TikTok", editionBadge: "亚太版",
            subtitle: "日/韩/东南亚/台区 · 事务同步 + 防还原",
            tag: "亚太区短视频底栏同样通透",
            detail: "针对 TikTok 亚太版（com.ss.iphone.ugc.Ame）独立适配：同一 SQLite 事务同步 UnifyStorage.sqlite 三条记录与辅助缓存，自动兼容防还原触发器（彻底修复 changes=0 报错），并支持独立开关防还原保护。与国际版完全隔离，互不串备份。",
            symbol: "music.note",
            colors: [Color(red: 0.98, green: 0.16, blue: 0.34), Color(red: 0.12, green: 0.86, blue: 0.84)],
            notes: [
                "包名：com.ss.iphone.ugc.Ame（TikTok 亚太版，真机实测通过）",
                "数据库：Library/AWEStorage/UnifyStorage.sqlite（groupData / persistDataKey / settings）",
                "实验键：ttk_tabbar_liquid_glass_enabled、ttk_tabbar_non_fullscreen_liquid_glass_enabled",
                "独立基线备份：Documents/Backups/TikTokAme/<容器 UUID>/（与国际版完全隔离）",
                "支持独立开启「防还原保护」触发器，开启/关闭/还原全链路事务回滚保护。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126) · GlassForSlabs (VincentGan260) · LiquidGlassHelper (zhosix)",
            bundleID: "com.ss.iphone.ugc.Ame",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "好友", symbol: "person.2.fill"),
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "我", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "x", kind: .x, category: .community, title: "X", editionBadge: "7项灰度",
            subtitle: "多账号选择 · 7 项液态玻璃 + 官方高光入口",
            tag: "让时间线与快捷操作通透悬浮",
            detail: "移植 GlassAssistant 2.1.0 完整 X 引擎：支持识别本机所有已登录 X 账号，写入全部 7 项液态玻璃布尔灰度（主开关、快捷发帖、帖子缩放、滚动覆盖、Jetfuel 与官方高光入口）及校验串，并同步当前账号的官方高光开关入口（默认关闭高光，可在 X 外观设置中自由开关）。",
            symbol: "xmark",
            colors: [Color(red: 0.22, green: 0.25, blue: 0.32), Color(red: 0.08, green: 0.52, blue: 0.96)],
            notes: [
                "包名：com.atebits.Tweetie2（适配 X 12.52 / 12.53+）",
                "数据位置：Documents/com.twitter.TFSFeatureSwitches.config/app.featureswitches.4.<accountID>",
                "7 项灰度：主开关、快捷发帖、缩放、滚动、Jetfuel、高光开关入口（2项）+ 校验键",
                "按账号独立备份至 Documents/Backups/X/OriginalSettings/，恢复时仅还原这 7 项，保留其他灰度。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.atebits.Tweetie2",
            previewTabs: [
                .init(title: "主页", symbol: "house.fill"),
                .init(title: "探索", symbol: "magnifyingglass"),
                .init(title: "Grok", symbol: "sparkle"),
                .init(title: "通知", symbol: "bell.fill"),
                .init(title: "私信", symbol: "envelope.fill")
            ]
        ),
        AppModule(
            id: "xhs", kind: .xhs, category: .community, title: "小红书", editionBadge: "双模式",
            subtitle: "直板优化 / 全局版 · JSON + MMKV v3",
            tag: "让发现页多一份清透",
            detail: "同步改写 representation JSON 与 MMKV v3，写入玻璃开关与折叠判定数组 ios_device_foldable_arr。提供「直板优化版（保留直板笔记/搜索/视频布局）」与「全局版」双模式，写入后不锁文件避免 MMKV 异常；仅支持 iOS 27.1+，建议开启前开启飞行模式断网操作。",
            symbol: "book.fill",
            colors: [Color(red: 1.00, green: 0.20, blue: 0.30), Color(red: 0.84, green: 0.06, blue: 0.20)],
            notes: [
                "包名：com.xingin.discover（已复核 9.59.1+）",
                "配置：storage.infra.configCenter.representation + MMKV v3（及 .crc）",
                "仅支持 iOS 27.1 及以上系统；建议断网开启并先断网启动小红书确认效果后再联网。",
                "若被服务端同步写回导致失效，重新开启一次即可。"
            ],
            credits: "RedGlassSwitch (anothermio-pixel) · GlassForSlabs (VincentGan260) · LiquidGlassHelper (zhosix)",
            bundleID: "com.xingin.discover",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "热门", symbol: "flame.fill"),
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "我", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "weibo", kind: .weibo, category: .community, title: "微博", editionBadge: "WBAB2",
            subtitle: "账号优先双字典 · 清理版本拦截",
            tag: "开启本地液态玻璃实验底栏",
            detail: "按微博 16.12.1+ WBAB2 SDK 路径改写 Library/Preferences 下账号优先实验表，同步写入 server 字典与最高优先级 manual 字典，并移除版本字典里可能让实验失效的同键，首次保存快照并冻结缓存防写回。",
            symbol: "text.bubble.fill",
            colors: [Color(red: 1.00, green: 0.54, blue: 0.18), Color(red: 0.92, green: 0.24, blue: 0.16)],
            notes: [
                "包名：com.sina.weibo（微博 16.12.1+）",
                "主开关：p_current_liquidGlass_tab_enable = \"true\"；禁用开关：feature_use_liquidGlass_tab_disable = \"false\"",
                "已登录改写 <uid>_WBAB2Configuration.plist，未登录改写 WBAB2GlobalConfiguration.plist。"
            ],
            credits: "WBDuoGlass (QQ1828848182) · GlassForSlabs (VincentGan260)",
            bundleID: "com.sina.weibo",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "视频", symbol: "play.circle.fill"),
                .init(title: "发现", symbol: "magnifyingglass"),
                .init(title: "消息", symbol: "envelope.fill"),
                .init(title: "我", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "instagram", kind: .instagram, category: .social, title: "Instagram", editionBadge: "多账号",
            subtitle: "按账号开启 · 系统原生 / 自制双样式",
            tag: "为每个账号定制玻璃悬浮底栏",
            detail: "自动定位 group.com.burbn.instagram 共享容器与账号目录，仅合并 mc_overrides.json 中组 98398:ig_ios_igds_lucent_m1 参数 1（tab_bar_style）：2 = 系统原生液态玻璃（推荐），1 = Instagram 自制样式，0 = 关闭。",
            symbol: "camera.fill",
            colors: [Color(red: 0.88, green: 0.22, blue: 0.52), Color(red: 0.52, green: 0.16, blue: 0.78)],
            notes: [
                "包名：com.burbn.instagram（共享组 group.com.burbn.instagram）",
                "参数：98398:ig_ios_igds_lucent_m1 参数 1（2 原生 / 1 自制 / 0 关闭）",
                "按账号独立备份至 Documents/Backups/Instagram/，还原不覆盖其他灰度。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.burbn.instagram",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "搜索", symbol: "magnifyingglass"),
                .init(title: "Reels", symbol: "film.fill"),
                .init(title: "主页", symbol: "person.crop.circle.fill")
            ]
        ),
        AppModule(
            id: "facebook", kind: .facebook, category: .social, title: "Facebook", editionBadge: nil,
            subtitle: "共享容器覆盖 · 系统原生玻璃底栏",
            tag: "开启系统原生悬浮玻璃底栏",
            detail: "自动识别 group.com.facebook.Facebook 共享容器，校验参数映射后仅合并 mobileconfig/mc_overrides.json 组 80843 参数 0（enable_floating_tab_bar_infra）与 139（use_native_tab_bar），作用于当前安装全部账号。",
            symbol: "person.2.fill",
            colors: [Color(red: 0.08, green: 0.46, blue: 0.98), Color(red: 0.03, green: 0.28, blue: 0.82)],
            notes: [
                "包名：com.facebook.Facebook（共享组 group.com.facebook.Facebook）",
                "实验组：80843:fbios_navigation_floating_tab_bar（参数 0、139）",
                "首次操作自动保存基线至 Documents/Backups/Facebook/OriginalOverrides/。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.facebook.Facebook",
            previewTabs: [
                .init(title: "动态", symbol: "house.fill"),
                .init(title: "好友", symbol: "person.2.fill"),
                .init(title: "视频", symbol: "play.tv.fill"),
                .init(title: "通知", symbol: "bell.fill")
            ]
        ),
        AppModule(
            id: "messenger", kind: .messenger, category: .social, title: "Messenger", editionBadge: "新增",
            subtitle: "共享容器覆盖 · 浮动底栏液态交互",
            tag: "全新收录 Meta Messenger 玻璃底栏",
            detail: "移植自 GlassAssistant 2.1.0：自动识别 group.com.facebook.Messenger 共享 AppGroup 容器，仅合并 mobileconfig/mc_overrides.json 中组 102680:mios_liquid_glass 参数 176（floating_tab_bar_interactions），支持原子回读校验与逐项还原。",
            symbol: "bolt.horizontal.circle.fill",
            colors: [Color(red: 0.00, green: 0.60, blue: 1.00), Color(red: 0.63, green: 0.20, blue: 1.00), Color(red: 1.00, green: 0.32, blue: 0.50)],
            notes: [
                "包名：com.facebook.Messenger（共享组 group.com.facebook.Messenger）",
                "目标文件：共享容器 mobileconfig/mc_overrides.json",
                "实验组：102680:mios_liquid_glass，参数 176（floating_tab_bar_interactions）",
                "首次操作保存基线至 Documents/Backups/Messenger/OriginalOverrides/。"
            ],
            credits: "GlassAssistant 2.1.0 (ssdsl0126)",
            bundleID: "com.facebook.Messenger",
            previewTabs: [
                .init(title: "聊天", symbol: "bubble.left.fill"),
                .init(title: "快拍", symbol: "square.stack.fill"),
                .init(title: "通话", symbol: "phone.fill"),
                .init(title: "菜单", symbol: "line.3.horizontal")
            ]
        ),
        AppModule(
            id: "bili", kind: .bili, category: .media, title: "哔哩哔哩", editionBadge: "国内版",
            subtitle: "自适应布局底栏 · 结构校验回滚",
            tag: "让追番与逛首页底栏更通透",
            detail: "改写 Library/Preferences/dd_core_data.plist 中的 dd.adaptive_layout.enabled 并写入 adaptive_layout.ios_models 兼容项，写入前校验结构，失败自动回滚。与国际版完全独立。",
            symbol: "play.tv.fill",
            colors: [Color(red: 0.08, green: 0.72, blue: 0.92), Color(red: 0.02, green: 0.48, blue: 0.78)],
            notes: [
                "包名：tv.danmaku.bilianime（哔哩哔哩国内版）",
                "目标文件：Library/Preferences/dd_core_data.plist",
                "备份文件：Library/Preferences/dd_core_data.glassbackup.plist"
            ],
            credits: "Bilibili-GlassHelper · GlassAssistant (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "tv.danmaku.bilianime",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "动态", symbol: "windmill.fill"),
                .init(title: "会员购", symbol: "bag.fill"),
                .init(title: "我的", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "biliIntl", kind: .bili, category: .media, title: "bilibili", editionBadge: "国际版",
            subtitle: "海外版自适应底栏 · 独立备份",
            tag: "海外版底栏同样清透优雅",
            detail: "独立适配 bilibili 国际版（com.bilibili.inter），改写 dd_core_data.plist 的自适应布局开关与机型兼容数组，与国内版互不影响。",
            symbol: "globe.americas.fill",
            colors: [Color(red: 1.00, green: 0.44, blue: 0.64), Color(red: 0.92, green: 0.22, blue: 0.48)],
            notes: [
                "包名：com.bilibili.inter（国际版 6.10.1+）",
                "目标文件：Library/Preferences/dd_core_data.plist",
                "备份文件：Library/Preferences/dd_core_data.glassbackup.plist"
            ],
            credits: "Bilibili-GlassHelper · GlassAssistant (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.bilibili.inter",
            previewTabs: [
                .init(title: "Home", symbol: "house.fill"),
                .init(title: "Anime", symbol: "sparkles.tv.fill"),
                .init(title: "Explore", symbol: "safari.fill"),
                .init(title: "Me", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "youtube", kind: .youtube, category: .media, title: "YouTube", editionBadge: "播放器",
            subtitle: "ColdConfig Protobuf · 播放控制栏玻璃",
            tag: "让播放器控制栏与迷你栏通透折射",
            detail: "解析 Library/Application Support/com.youtube.AppScoped.BlobStore/[coldConfigGroup]data 的 NSKeyedArchiver 与 ColdConfig Protobuf，仅精准替换实验标志 0x2ba0165（enableLiquidGlassEffect=true）与 0x2ba0166（liquidGlassEffectStyle=2 clear），不破坏其他配置也不锁定文件。",
            symbol: "play.rectangle.fill",
            colors: [Color(red: 0.98, green: 0.14, blue: 0.14), Color(red: 0.74, green: 0.04, blue: 0.08)],
            notes: [
                "包名：com.google.ios.youtube（YouTube 21.51.1+）",
                "目标文件：.../com.youtube.AppScoped.BlobStore/[coldConfigGroup]data",
                "生效范围：播放器控制栏、迷你播放器、广告 CTA 等毛玻璃组件；首页底栏不受该开关影响。"
            ],
            credits: "GlassForSlabs v2.2 (VincentGan260)",
            bundleID: "com.google.ios.youtube",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "Shorts", symbol: "bolt.fill"),
                .init(title: "订阅", symbol: "rectangle.stack.fill"),
                .init(title: "我", symbol: "person.circle.fill")
            ]
        ),
        AppModule(
            id: "taobao", kind: .taobao, category: .lifestyle, title: "淘宝", editionBadge: nil,
            subtitle: "orange_storage 6 键联动 · 系统玻璃底栏",
            tag: "回归原生通透的系统液态玻璃底栏",
            detail: "同步改写 Documents/orange_storage 下 TBUIKitConfig 与 launch 缓存中的 6 个底栏控制键（关闭 DeprecatedSystemTabV2 等自定义底栏开关、开启系统底栏玻璃叠加与触摸优先级），不区分账号。",
            symbol: "bag.fill",
            colors: [Color(red: 1.00, green: 0.46, blue: 0.12), Color(red: 0.92, green: 0.20, blue: 0.06)],
            notes: [
                "包名：com.taobao.taobao4iphone",
                "配置位置：Documents/orange_storage/orange_config_*_TBUIKitConfig.json 与 orange_launch_configs_*.json",
                "首次写入前自动备份至 Documents/Backups/Taobao/manifest.plist。"
            ],
            credits: "GlassAssistant (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.taobao.taobao4iphone",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "逛逛", symbol: "sparkles"),
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "购物车", symbol: "cart.fill"),
                .init(title: "我的", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "jd", kind: .jd, category: .lifestyle, title: "京东", editionBadge: nil,
            subtitle: "主题 + 灰度 + 偏好导航三处同步",
            tag: "让熟悉的购物底栏轻盈悬浮",
            detail: "同步更新主题缓存 result 导航字段、灰度文件 GlassEffectAdapter.Switch.enable 与 JDTabBar.AINavStartVersion.value、以及偏好中的 JDTabBar_theme_nextNavType 字典；仅锁定灰度文件避免回写。",
            symbol: "cart.fill",
            colors: [Color(red: 0.95, green: 0.22, blue: 0.22), Color(red: 0.76, green: 0.06, blue: 0.10)],
            notes: [
                "包名：com.360buy.jdmobile（京东 16.2.50+）",
                "同步主题 plist、JDMobileConfigFile.plist 与偏好 plist 三处配置",
                "开启时仅锁定灰度文件及其目录，还原时自动解锁并恢复首次备份字段。"
            ],
            credits: "GlassAssistant (ssdsl0126) · GlassForSlabs (VincentGan260)",
            bundleID: "com.360buy.jdmobile",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "新品", symbol: "sparkles"),
                .init(title: "购物车", symbol: "cart.fill"),
                .init(title: "我的", symbol: "person.fill")
            ]
        ),
        AppModule(
            id: "dp", kind: .dp, category: .lifestyle, title: "大众点评", editionBadge: nil,
            subtitle: "Halo 配置补丁 · 自动冻结与解冻",
            tag: "为探店底栏打开液态玻璃",
            detail: "定位 dp_halo_config_storage 下的 Halo_cip_key_newparam，把 enable_home_liquid_tabbar 布尔值改为 true；写入前完整备份原文件并标记不可变，还原时自动解冻恢复。",
            symbol: "fork.knife",
            colors: [Color(red: 1.00, green: 0.44, blue: 0.26), Color(red: 0.90, green: 0.16, blue: 0.14)],
            notes: [
                "包名：com.dianping.dpscope",
                "目标文件：Documents/com.cipstorage.archiver/public/dp_halo_config_storage/.../Halo_cip_key_newparam",
                "备份位置：Documents/Backups/DP/Halo_backup_original.bplist"
            ],
            credits: "DP-GlassHelper · GlassForSlabs (VincentGan260)",
            bundleID: "com.dianping.dpscope",
            previewTabs: [
                .init(title: "首页", symbol: "house.fill"),
                .init(title: "发现", symbol: "compass.drawing"),
                .init(title: "消息", symbol: "bubble.left.fill"),
                .init(title: "我的", symbol: "person.fill")
            ]
        )
    ]

    static let all: [AppModule] = allModules
}

// MARK: - 操作结果与全局应用状态

struct OperationOutcome: Identifiable, Equatable {
    let id = UUID()
    let ok: Bool
    let message: String
    let date: Date
}

@MainActor
final class AppState: ObservableObject {
    static let welcomeKey = "GKWelcomeAcknowledged_v1"

    @Published var outcomes: [String: OperationOutcome] = [:]
    @Published var logs: [String: String] = [:]
    @Published var running: Set<String> = []
    @Published var enabledStates: [String: Bool] = [:]
    @Published var moduleInfo: [String: [String: Any]] = [:]
    @Published var installedIDs: Set<String> = []
    @Published var scanningInstalled: Bool = false

    @Published var sandboxOK: Bool = false
    @Published var sandboxRoute: String = ""
    @Published var sandboxDetail: String = ""
    @Published var probingSandbox: Bool = true

    @Published var batchRunning: Bool = false
    @Published var batchProgressText: String = ""

    @Published var showWelcome: Bool = !UserDefaults.standard.bool(forKey: welcomeKey)

    init() {
        for mod in AppModule.all {
            if UserDefaults.standard.object(forKey: "ZBEnabled_\(mod.id)") != nil {
                enabledStates[mod.id] = UserDefaults.standard.bool(forKey: "ZBEnabled_\(mod.id)")
            }
        }
        DiagnosticsCenter.recordLifecycle("玻璃大王启动")
        DispatchQueue.global(qos: .utility).async {
            ZBXHSStore.unlockLegacyLocks()
            BackupStore.startupIfEnabled()
        }
        refreshSandboxAndInstalled()
    }

    func acknowledgeWelcome() {
        UserDefaults.standard.set(true, forKey: Self.welcomeKey)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            showWelcome = false
        }
    }

    func isRunning(_ module: AppModule) -> Bool {
        running.contains(module.id)
    }

    var enabledCount: Int {
        AppModule.all.filter { enabledStates[$0.id] == true }.count
    }

    func refreshSandboxAndInstalled() {
        probingSandbox = true
        scanningInstalled = true
        let modules = AppModule.all
        DispatchQueue.global(qos: .userInitiated).async {
            let backend = ZBBackend.shared()
            let info = backend.probeSandboxStatus() as NSDictionary
            let ok = (info["ok"] as? NSNumber)?.boolValue ?? false
            let route = info["route"] as? String ?? ""
            let detail = info["detail"] as? String ?? ""

            // 快速容器探测（绝不触发慢速全盘 inode 扫描）
            var found: Set<String> = []
            if ok {
                for mod in modules {
                    if let path = backend.fastContainer(forBundle: mod.bundleID, log: nil), !path.isEmpty {
                        found.insert(mod.id)
                    }
                }
            }
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                    self.probingSandbox = false
                    self.scanningInstalled = false
                    self.sandboxOK = ok
                    self.sandboxRoute = route
                    self.sandboxDetail = detail
                    if !found.isEmpty {
                        self.installedIDs = found
                    }
                }
            }
        }
    }

    func run(_ module: AppModule, action: ModuleAction, option: Int = 0, account: String? = nil, completion: ((Bool) -> Void)? = nil) {
        guard !running.contains(module.id) else { completion?(false); return }
        running.insert(module.id)
        DispatchQueue.global(qos: .userInitiated).async {
            let ctx = ISBContext(forModuleID: module.id, bundleID: module.bundleID, variant: option, account: account)
            let result = ISBModuleRegistry.perform(action.isbAction, moduleID: module.id, context: ctx)
            let outcome = OperationOutcome(ok: result.ok, message: result.message, date: Date())
            let logText = result.log
            let enabledInfo = (result.info["enabled"] as? NSNumber)?.boolValue
            let infoDict = result.info as? [String: Any] ?? [:]

            DiagnosticsCenter.record(moduleID: module.id, title: module.title,
                                     action: action.title, ok: result.ok,
                                     message: result.message, log: logText)
            BackupStore.syncAfterOperation()

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    self.outcomes[module.id] = outcome
                    self.logs[module.id] = logText
                    if !infoDict.isEmpty {
                        self.moduleInfo[module.id] = infoDict
                    }
                    if let enabledInfo, result.ok {
                        self.enabledStates[module.id] = enabledInfo
                        UserDefaults.standard.set(enabledInfo, forKey: "ZBEnabled_\(module.id)")
                    }
                    if result.ok || (infoDict["container"] as? String)?.isEmpty == false {
                        self.installedIDs.insert(module.id)
                    }
                    self.running.remove(module.id)
                }
                if action != .inspect {
                    if result.ok { GKHaptic.success() } else { GKHaptic.error() }
                }
                completion?(result.ok)
            }
        }
    }

    /// 独立切换 TikTok 防还原保护（SQLite 触发器），同时支持国际版与亚太版。
    func setTikTokAntiReset(_ module: AppModule, enabled: Bool, completion: ((Bool) -> Void)? = nil) {
        guard module.kind == .tiktok, !running.contains(module.id) else { completion?(false); return }
        running.insert(module.id)
        let bundle = module.bundleID
        let bkName = (bundle == "com.ss.iphone.ugc.Ame") ? "TikTokAme" : "TikTokGlobal"
        DispatchQueue.global(qos: .userInitiated).async {
            let logBuf = NSMutableString()
            let result = ZBTikTokStore.setAntiReset(enabled, bundle: bundle, backupName: bkName, log: logBuf)
            let outcome = OperationOutcome(ok: result.ok, message: result.message, date: Date())
            let logText = result.log
            let infoDict = result.info as? [String: Any] ?? [:]

            DiagnosticsCenter.record(moduleID: module.id, title: module.title,
                                     action: enabled ? "开启防还原" : "关闭防还原",
                                     ok: result.ok, message: result.message, log: logText)
            BackupStore.syncAfterOperation()

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    self.outcomes[module.id] = outcome
                    self.logs[module.id] = logText
                    if !infoDict.isEmpty {
                        self.moduleInfo[module.id] = infoDict
                    }
                    self.running.remove(module.id)
                }
                if result.ok { GKHaptic.success() } else { GKHaptic.error() }
                completion?(result.ok)
            }
        }
    }

    /// 自由应用 X（Twitter）单一项或多项液态玻璃灰度开关（含可选本机高光偏好）。
    func applyXFeatures(_ module: AppModule,
                        features: [String: Bool],
                        highlightsPref: Bool? = nil,
                        account: String? = nil,
                        completion: ((Bool) -> Void)? = nil) {
        guard module.kind == .x, !running.contains(module.id) else { completion?(false); return }
        running.insert(module.id)
        var nsMap: [String: NSNumber] = [:]
        for (k, v) in features { nsMap[k] = NSNumber(value: v) }
        let hlNum: NSNumber? = highlightsPref.map { NSNumber(value: $0) }
        DispatchQueue.global(qos: .userInitiated).async {
            let logBuf = NSMutableString()
            let result = ZBXStore.applyFeatures(nsMap, highlightsPref: hlNum, account: account, log: logBuf)
            let outcome = OperationOutcome(ok: result.ok, message: result.message, date: Date())
            let logText = result.log
            let infoDict = result.info as? [String: Any] ?? [:]
            let enabledInfo = (infoDict["enabled"] as? NSNumber)?.boolValue

            DiagnosticsCenter.record(moduleID: module.id, title: module.title,
                                     action: "自定义灰度",
                                     ok: result.ok, message: result.message, log: logText)
            BackupStore.syncAfterOperation()

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    self.outcomes[module.id] = outcome
                    self.logs[module.id] = logText
                    if !infoDict.isEmpty {
                        self.moduleInfo[module.id] = infoDict
                    }
                    if let enabledInfo, result.ok {
                        self.enabledStates[module.id] = enabledInfo
                        UserDefaults.standard.set(enabledInfo, forKey: "ZBEnabled_\(module.id)")
                    }
                    self.running.remove(module.id)
                }
                if result.ok { GKHaptic.success() } else { GKHaptic.error() }
                completion?(result.ok)
            }
        }
    }

    /// 开关语义：开启 → 写入配置；关闭 → 优先还原原始备份，无备份时退回写入关闭值。
    func setToggle(_ module: AppModule, on: Bool, option: Int, account: String? = nil, completion: @escaping (Bool) -> Void) {
        guard !running.contains(module.id) else { completion(false); return }
        if on {
            run(module, action: .enable, option: option, account: account) { [weak self] ok in
                if ok {
                    self?.enabledStates[module.id] = true
                    UserDefaults.standard.set(true, forKey: "ZBEnabled_\(module.id)")
                }
                completion(ok)
            }
            return
        }
        run(module, action: .restore, option: option, account: account) { [weak self] ok in
            guard let self else { completion(ok); return }
            if ok {
                self.enabledStates[module.id] = false
                UserDefaults.standard.set(false, forKey: "ZBEnabled_\(module.id)")
                completion(true)
                return
            }
            if ISBModuleRegistry.supportsDisable(module.id) {
                self.run(module, action: .disable, option: option, account: account) { [weak self] ok2 in
                    if ok2 {
                        self?.enabledStates[module.id] = false
                        UserDefaults.standard.set(false, forKey: "ZBEnabled_\(module.id)")
                    }
                    completion(ok2)
                }
            } else {
                completion(false)
            }
        }
    }

    // MARK: - 批量开关

    private func batchOption(for module: AppModule) -> Int {
        switch module.kind {
        case .xhs: return 1 // 默认直板优化版
        default: return 0
        }
    }

    func setToggleBatch(_ modules: [AppModule], on: Bool) {
        guard !batchRunning else { return }
        let queue = modules.filter { !running.contains($0.id) }
        guard !queue.isEmpty else { return }
        batchRunning = true
        runBatchStep(queue, index: 0, on: on)
    }

    private func runBatchStep(_ queue: [AppModule], index: Int, on: Bool) {
        guard index < queue.count else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                batchRunning = false
                batchProgressText = ""
            }
            GKHaptic.success()
            return
        }
        let mod = queue[index]
        batchProgressText = "\(on ? "正在开启" : "正在关闭") \(mod.title)（\(index + 1)/\(queue.count)）"
        guard !running.contains(mod.id) else {
            runBatchStep(queue, index: index + 1, on: on)
            return
        }
        setToggle(mod, on: on, option: batchOption(for: mod)) { [weak self] ok in
            guard let self else { return }
            if ok {
                self.enabledStates[mod.id] = on
                UserDefaults.standard.set(on, forKey: "ZBEnabled_\(mod.id)")
            }
            self.runBatchStep(queue, index: index + 1, on: on)
        }
    }
}
