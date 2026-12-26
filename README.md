<div align="center">

<h1>净界 · ClearAsset</h1>

<p>
  <strong>不记繁琐流水，只看真实身价。</strong><br/>
  面向 Android 与 iOS 的极简、纯本地开源个人资产快照与消费推算工具
</p>

<p>
  <a href="https://github.com/AlterDarkaling/clear-asset/releases/latest">
    <img src="https://img.shields.io/github/v/release/AlterDarkaling/clear-asset?style=flat-square&color=007AFF&label=%E6%9C%80%E6%96%B0%E7%89%88%E6%9C%AC" alt="Latest Release"/>
  </a>
  <a href="https://github.com/AlterDarkaling/clear-asset/actions/workflows/ci.yml">
    <img src="https://img.shields.io/github/actions/workflow/status/AlterDarkaling/clear-asset/ci.yml?branch=main&style=flat-square&label=CI%20%E6%9E%84%E5%BB%BA" alt="CI Status"/>
  </a>
  <img src="https://img.shields.io/badge/%E6%94%AF%E6%8C%81%E5%B9%B3%E5%8F%B0-Android%20%7C%20iOS-3B82F6?style=flat-square" alt="Platforms"/>
  <img src="https://img.shields.io/badge/%E9%9A%90%E7%A7%81%E6%9E%B6%E6%9E%84-100%25%20%E6%9C%AC%E5%9C%B0%E7%A6%BB%E7%BA%BF-10B981?style=flat-square" alt="Local First"/>
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/AlterDarkaling/clear-asset?style=flat-square&color=64748B&label=%E5%BC%80%E6%BA%90%E5%8D%8F%E8%AE%AE" alt="License"/>
  </a>
</p>

<p>
  <a href="#-%E7%AB%8B%E5%8D%B3%E4%B8%8B%E8%BD%BD%E4%B8%8E%E5%AE%89%E8%A3%85">下载安装</a> •
  <a href="#-%E7%95%8C%E9%9D%A2%E9%A2%84%E8%A7%88">界面预览</a> •
  <a href="#-%E4%B8%BA%E4%BB%80%E4%B9%88%E9%80%89%E6%8B%A9%E5%87%80%E7%95%8C">核心理念</a> •
  <a href="#-%E5%B8%B8%E8%A7%81%E9%97%AE%E9%A2%98-faq">常见问题</a> •
  <a href="#-%E5%8F%82%E4%B8%8E%E5%BC%80%E5%8F%91">参与开发</a>
</p>

</div>

---

钱分散在微信、支付宝、各家银行卡、基金股票和信用卡里，每天还要在各平台之间“左手倒右手”？  
**净界（ClearAsset）** 放弃了买瓶水都要记一笔的痛苦流水账——你只需要在发薪日或想起的时候，逐个更新手头各个账户的**当前余额**。系统会自动把同一天内的多次修改合并成当日真实资产快照，为你画出清晰的身价趋势、月度复盘，并在不记流水的前提下反推出每个发薪周期的真实花销。

---

## 📱 界面预览

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/images/home_light.png" width="200" alt="资产首页（浅色）"/><br/>
      <sub><b>资产首页（浅色）</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/images/home_dark.png" width="200" alt="资产首页（深色）"/><br/>
      <sub><b>资产首页（深色）</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/images/analytics_trends.png" width="200" alt="资产走势与结构"/><br/>
      <sub><b>走势与资产结构</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/images/analytics_payday.png" width="200" alt="发薪周期消费推算"/><br/>
      <sub><b>发薪周期消费推算</b></sub>
    </td>
  </tr>
</table>

---

## 📥 立即下载与安装

### Android 用户（推荐直接下载 APK）
1. 前往 [**Releases 最新发布页**](https://github.com/AlterDarkaling/clear-asset/releases/latest) 下载对应安装包：
   - **`ClearAsset-v*-android-arm64.apk`**（**推荐**，约 22 MB，适用于绝大多数现代 64 位安卓手机）
   - **`ClearAsset-v*-android-universal.apk`**（全架构通用版，仅在上面版本无法安装时使用；自 `v1.4.0+` 起与 `arm64` 统一 `versionCode`，可无损互切覆盖升级）
2. 在手机上打开 `.apk` 文件安装即可（首次安装若系统提示“未知来源应用”，按引导允许安装即可）。
3. 也可以在 [**Actions 构建页**](https://github.com/AlterDarkaling/clear-asset/actions/workflows/ci.yml) 的最新通过记录底部下载 `clearasset-android-apks` 体验开发版。

### iOS 用户（自签安装未签名 `.ipa`）
1. 在 [**Releases 最新发布页**](https://github.com/AlterDarkaling/clear-asset/releases/latest) 下载 **`ClearAsset-v*-ios-unsigned.ipa`**。
2. 由于本项目未上架付费开发者账号的 App Store，Release 中提供的是**未签名 `.ipa`**，无法在 iPhone 上直接点开安装；请使用 **AltStore / SideStore / Sideloadly / 爱思助手**（用你自己的 Apple ID 签名）或 **TrollStore** 导入安装到手机。
3. 如果你有 Mac 电脑，也可以直接克隆仓库用 Xcode 编译运行（支持 Face ID 面容解锁，详见文末[参与开发](#-参与开发)）。

---

## 💡 为什么选择「净界」？

| 常见痛点 | 传统流水记账 App | 净界（ClearAsset） |
| :--- | :--- | :--- |
| **坚持难度** | 每笔买菜、打车都要手动分类，两周就弃坑 | **只更新结果余额**，每月花几分钟也能坚持一辈子 |
| **左手倒右手** | 银行卡转微信、还信用卡容易记成双倍收支 | **按自然日合并快照**，同日多次改卡互不影响，走势不抽风 |
| **知道花了多少钱** | 必须一笔不错才能算准月支出 | **发薪周期反推**：`确认入账 - 流动净资产增长 = 真实支出` |
| **隐私与广告** | 联网云同步、诱导绑卡、会员墙、开屏广告 | **100% 纯本地离线**，无广告、无内购、代码完全开源 |

---

## ✨ 核心功能

- **📸 自然日余额快照 & 撤销回滚，不惧“左手倒右手”**  
  点击任意账户直接修改当前余额（打开弹窗自动聚焦并全选数值，支持直接覆盖输入），同一天内的多次调整自动覆盖为当日最终状态；未修改的账户自动沿用最近一次已知余额。万一昨天漏记了，还支持直接**补录或纠偏历史日期**，以及**单条变动记录删除/回滚与一键撤销**（同日多条自动回滚至上一条，单条则移除该日快照）。
- **🗂️ 钱迹式两步资产分类、真实品牌图标 & 自由计入开关**  
  新建账户按 **流动资金**（微信、零钱通、支付宝、余额宝、银行卡子分类等）、**投资理财**（基金、股票、黄金、债券、固收、加密货币、公积金）与 **负债**（信用卡子分类、花呗、借呗、白条、月付）清晰分类，选定图标自动填充默认名称，银行列表仅在选择“银行卡 / 信用卡”时弹出，不再一屏堆满。内置 Simple Icons 等真实品牌矢量图标（含京东金融/白条、数字人民币及微信/支付宝生态账户官方徽标），并支持单账户关闭 **「计入总资产」**，列表显示紧凑 `不计入` 标记；当存在未计入账户时，图表页顶部按需出现 **`含未计入`** 开关，可在 **走势与结构** 与 **总结** 中一键查看全盘资产对比。
- **📊 计入负债的默认净资产图表 & 总结（按月 / 按年）**  
  默认 **净资产** 视图将负债纳入结构占比、月度资产与负债演进柱图及账户排行，配合紧凑单行 5 档范围切换 **7天 / 30天 / 按月 / 按年 / 全部**，手指拖动即可用毛玻璃浮层查看任意日期的精确数值与涨跌。**总结**支持 **按月 / 按年** 一键切换与年月快捷选择弹窗，清晰呈现月度或全年净增减、12 个月月度柱状对比、最高/最低点与账户变动榜。
- **💸 独立「发薪周期 · 真实消费推算」& 账面变化**  
  顶部 **「账面变化」** 卡片直接展示 **距上次记账** 与 **月初至今** 的带符号净资产变动与日均变化（如 `-¥342.00`，未开启发薪周期同样可见）。设置每月发薪日（支持 `1~28号` 或 `月末最后一天`，默认开启**遇周末自动提前至周五**，遇到春节/国庆调休还可单期手动微调日期）。每月一键确认工资或补充大额奖金/理财划转，自动剔除股票基金涨跌干扰，算出这个发薪周期到底花了多少钱、存下了多少。
- **🎨 iOS 风格毛玻璃 & 深浅双主题**  
  跟随系统自动切换浅色 / 深色模式，支持 **绿涨红跌 / 红涨绿跌** 一键切换，内置近 50 套主流支付平台、金融品类与商业银行矢量图标。
- **🔐 绝对隐私、零权限文件存取 & AI 分析报告导出**  
  支持首页小眼睛一键隐藏金额、启动指纹/面容解锁、切后台自动弹出毛玻璃遮罩并开启系统防截屏保护（`FLAG_SECURE` / iOS 后台模糊幕布，iOS 数据库亦已排除 iCloud 备份）；导出支持**直接保存到手机本地目录（SAF）**与**系统分享**（临时分享缓存自动清理），另内置 **「导出 AI 分析报告 (.md / .json)」**（无 UUID、元为单位、含口径说明与提问模板，支持一键复制粘贴给 AI）；并内置 **「清除记录 / 重置数据」** 双档安全清理。

---

## 📂 从外部软件迁移与表格导入（CSV / Excel）

从 `v1.1.0` 起，**「我的 → 导入表格 / 外部账单 (.csv / .xlsx)」** 支持直接导入历史资产表与常见外部账单（原生支持 UTF-8 与支付宝 **GBK** 编码、以及新版微信 **`.xlsx`** 文件）：

| 来源类型 | 数据本质 | 净界导入与单日分隔逻辑 |
| :--- | :--- | :--- |
| **净界每日资产表 (`.csv`)** | 每日结转快照 | 原样恢复或跨设备合并；按天去重恢复各账户历史节点 |
| **自建余额表 / 银行对账单 (`.csv`/`.xlsx`)** | 余额快照（支持宽表、长表、含“联机余额/账户余额”的银行流水） | **单日分隔**：同一自然日 `YYYY-MM-DD` 多行只取**当日最后一笔**余额 |
| **微信 / 支付宝 / 钱迹导出账单** | 钱迹 `平账(...)` 自动识别真实余额；普通流水按模式 B 基准日倒推 | 钱迹“平账”记录直接提取精确日终余额，其余按 `(账户, 自然日)` 归并净变化并结合基准日余额倒推，连续衔接改动历史 |

### 各平台账单导出步骤
- **微信支付**：`我 → 服务 → 钱包 → 账单 → 常见问题 → 下载账单`（选择“用于个人对账”，获取 `.xlsx` 或 `.csv`）
- **支付宝**：`我的 → 账单 → 右上角 ··· → 开具交易流水证明`（用于个人对账），或电脑网页版导出 `.csv`
- **钱迹 App**：`设置 → 导出数据 / 备份` 导出 Excel / CSV 表格

> **模式 B 使用提醒**：微信与支付宝账单不包含纯银行卡间转账或直接发到银行卡的工资；若用微信/支付宝账单倒推，建议**优先勾选「微信零钱 / 支付宝余额 / 余额宝 / 花呗」或钱迹完整全账户流水**；银行卡建议直接导入带“余额”列的对账单。  
> **OPPO / 华为 / 小米找文件提示**：在系统“安全访问文件管理”界面中如果“最近”为空，点击顶部 **「最近 ▾」** 下拉切换到 **「手机存储 / 下载 (Download)」** 即可选择 `.json` / `.csv` / `.xlsx`。

---

## ❓ 常见问题（FAQ）

<details>
<summary><b>1. 需要绑定银行卡密码或授权读取短信吗？</b></summary>

完全不需要，也不支持。所有余额均由你手动更新，App 发布版甚至不申请联网权限，你的资金密码和流水不会接触任何第三方服务器。
</details>

<details>
<summary><b>2. 换手机或重装 App 后数据怎么办？</b></summary>

因为所有数据都保存在本地，卸载前请在 **「我的 → 导出完整备份 (.json)」** 选择 **「保存到手机文件（推荐）」** 直接存入下载目录，或通过 **「系统分享」** 存到微信收藏与网盘；在新手机安装后点击 **「从备份恢复 (.json)」** 即可无损还原全部账户、历史快照、修改日志与发薪设置（在 OPPO 等机型若“最近”列表看不到文件，可在文件选择器顶部下拉切换至「下载 (Download)」目录）。
</details>

<details>
<summary><b>3. 为什么不统计“总收入”和“总支出”，首页也没放月涨跌？</b></summary>

因为快照记账不记录单笔消费流水，普通日期的零碎收支在余额里会自动抵消，首页保留最克制的「净资产 + 总资产/负债」即可；如果你想知道每个月真实花了多少钱，可以开启图表页里的 **「消费推算」**（按发薪周期用大笔入账减净资产增长来反推）。
</details>

<details>
<summary><b>4. 发薪日遇到周末或节假日提前发薪怎么算？</b></summary>

默认开启了「遇周末提前至周五」规则（周六/周日发薪自动对齐到周五）；如果是春节、国庆等特殊调休提前发薪，直接点击图表页「消费推算」顶部周期日期旁的小铅笔 `✎`，即可微调当期实际发薪日，且不影响之前已经算好的历史周期。
</details>

<details>
<summary><b>5. 目前支持外币多币种吗？</b></summary>

当前版本专注把单币种（人民币 `¥`）体验打磨到最稳、最准，暂未内置多币种实时汇率换算。
</details>

---

## 🛠️ 参与开发

欢迎提交 Issue 或 Pull Request！本项目基于 **Flutter + Riverpod 3 + Drift (SQLite)** 构建，本地不依赖任何后端服务或私有密钥，克隆即可运行。

<details>
<summary><b>展开本地构建与测试命令（开发者）</b></summary>

```bash
# 1. 克隆仓库
git clone https://github.com/AlterDarkaling/clear-asset.git
cd clear-asset

# 2. 安装依赖
flutter pub get

# 3. 生成 Drift 数据库代码
dart run build_runner build --delete-conflicting-outputs

# 4. 静态检查与全量测试（189 项单元/组件/端到端测试）
flutter analyze
flutter test

# 5. 运行或打包（Android / iOS）
flutter run
flutter build apk --release
```

</details>

---

## 📄 开源协议与声明

- 本项目源代码基于 [**MIT License**](LICENSE) 开源，欢迎自由使用、修改与二次分发。
- 应用内内置的银行与第三方支付平台矢量商标归各自权利人所有，仅作个人账户本地识别用途，其中 `assets/icons/brands/unionpay.svg` 遵循 CC-BY-SA-4.0（不按 MIT 再许可），详见 [**NOTICE**](NOTICE)。
