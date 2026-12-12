# 净界（ClearAsset）

净界（ClearAsset）是一款开源、本地优先（Local-First）的个人资产快照管理与趋势分析应用，基于 Flutter 构建，面向 Android 与 iOS 双端共享代码。

## 核心特性

- **自然日余额快照**：按账户逐个手动更新余额，同一天多次更新自动合并为当日最终快照，避免跨账户划转（“左手倒右手”）造成的假性波动，支持补录历史日期。
- **三大固定语义资产分类**：流动资金（微信、支付宝、银行卡、现金）、投资理财（基金、股票）、负债（信用卡、花呗、借款），所有金额计算严格使用整数“分”（`int`）杜绝浮点误差。
- **克制的现代视觉体验**：iOS 风格简约层次 + 克制毛玻璃效果 + 浅色/深色双主题，支持绿涨红跌 / 红涨绿跌语义色切换。
- **多维图表与月度复盘**：多周期资产走势、资产结构占比与按月演变、月度总结与账户变动榜，以及独立解耦的发薪周期真实支出推算。

## 本地优先与隐私声明

- **100% 本地离线存储**：所有账户与资产快照均保存在设备本地 SQLite 数据库中，无后端服务器、无云同步账号、无统计埋点。
- **零核心网络权限**：发布版 Android 清单不申请 `INTERNET` 权限，仅按需使用系统生物识别锁（`USE_BIOMETRIC` / Face ID）与本地文件导入导出。
- **数据完全自主**：支持 JSON 完整备份/恢复与 CSV 表格导出。

## 开发与构建命令

```bash
# 安装依赖
flutter pub get

# 生成 Drift 数据库代码
dart run build_runner build --delete-conflicting-outputs

# 静态代码检查
flutter analyze

# 运行全部测试
flutter test

# 构建 Android Debug APK
flutter build apk --debug
```

## 开源协议与商标声明

- 本项目基于 [MIT License](LICENSE) 开源。
- 第三方银行及支付平台品牌 Logo 商标权归各自权利人所有，详见 [NOTICE](NOTICE)。
