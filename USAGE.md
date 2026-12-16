# 中国移动 App 自动签到（KernelSU 模块）使用说明

> 模块版本：v1.0.10 · 作者：Suyaner · 仓库：https://github.com/Suyaner/cmcc-daily-sign

## 一、它是什么

一个 KernelSU / Magisk 模块：每天按设定时间自动完成中国移动 App 的「签到」活动。
**静默运行**：不亮屏、不弹界面、不常驻 App。开机自动启动一个极轻量的后台脚本（模块自身），
通过 App 的后台服务刷新登录会话，再用 HTTP 调官方接口签到。

## 二、前提条件

- 已 root 并安装 **KernelSU**（管理器支持模块 WebUI；Magisk 可用但无内置 WebUI）
- Android 10 及以上（系统自带 `curl`、`toybox`）
- 手机上装有「中国移动」App，并且**已在 App 里登录**（App 自身要能一键登录）
- 手机能正常访问 `wx.10086.cn`

## 三、安装

1. 下载模块包：仓库里的 `dist/CMCC_Daily_Sign_v1.0.10.zip`（或 Releases 页面）
2. KernelSU 管理器 → 模块 → 安装 → 选择 zip
3. **重启手机**（重启后模块 `service.sh` 会自动拉起守护）
4. 模块列表里 CMCC Daily Sign 右侧点「打开」进入 WebUI 配置页

## 四、WebUI 页面（iOS 风格）说明

| 区块 | 内容 |
| --- | --- |
| 顶部 | 模块名 + 当前版本（如 `v1.0.10`） |
| 运行状态 | **守护进程**（🟢运行中 / 🔴未运行）、上次心跳、今日签到（已签/未签）、上次签到（结果 + 时间） |
| 登录 / 刷新监测 | 登录状态（有效/无效/未知）、上次检测时间、上次刷新（时间 + 结果）、刷新间隔；按钮：**检测登录**、**刷新会话**、**立即签到** |
| 设置 | **每日签到时间**（默认 00:01，可改）、**会话刷新间隔**（分钟，5–1440，默认 30）、**保存设置** |
| 日志 | 完整运行日志，**刷新日志**、**清空日志** |
| 更新与关于 | 当前版本、最新版本、作者 Suyaner、仓库链接、**检查更新**、**查看新版本**（有更新时出现） |

说明：
- 守护进程每 30 秒写一次心跳，页面每 3 秒轮询；刚打开显示“未运行”时等几秒或重开。
- 「检测登录」= 用当前会话去 SSO 换会话并看是否有效；「刷新会话」= 后台启动 App 的 `MyAuthService` 刷新登录并存新会话；「立即签到」= 马上走一遍完整签到流程。
- 签到时间到点后：未签则自动签；今天已签过会显示 `already signed`，不会重复打签到接口。
- 如果到点时手机不可用/无网络，当天会每 30 分钟重试直到成功或过完当天。

## 五、配置文件（进阶，可不改）

路径：`/data/adb/cmcc_sign/config.sh`

```sh
SIGN_TIME=00:01
REFRESH_INTERVAL=30
PROVINCE=471
CITY=0471
```

- `SIGN_TIME`：每天签到时间，格式 `HH:MM`
- `REFRESH_INTERVAL`：会话刷新/登录检测间隔（分钟，5–1440）
- `PROVINCE` / `CITY`：手机号归属**省份 / 城市代码**，必须合法。默认 `471 / 0471`（内蒙古 / 呼和浩特）；其他省份请改成自己的（取 App 传给 H5 的 `provinceCode / cityCode`），否则接口返回“省份参数不合法”并会 302 到 403 页面。
- `userCheckId` 实测不校验，模块内置占位值；`carrierOperator` 用 `002`。
- WebUI 里改签到时间/刷新间隔会直接重写这个文件的 `SIGN_TIME / REFRESH_INTERVAL` 两行（保留 PROVINCE/CITY）。

其他状态文件（只读了解）：

| 路径 | 作用 |
| --- | --- |
| `/data/adb/cmcc_sign/status.env` | 心跳、守护 PID、登录/刷新/签到状态 |
| `/data/adb/cmcc_sign/log.txt` | 运行日志 |
| `/data/adb/cmcc_sign/signed_YYYYMMDD` | 当天签到成功的标记 |
| `/data/adb/cmcc_sign/token.txt`、`cookies.txt` | 自动更新的会话数据，不要外传 |

## 六、工作原理（简述）

1. 守护（`daemon.sh`）开机由 `service.sh` 启动，每 30 秒写心跳。
2. 每隔 `REFRESH_INTERVAL` 分钟：`am start-service` 启动 App 的后台服务 `com.water.richprocess.MyAuthService`（不是 Activity，不亮屏不切前台）→ 从 App 的 WebView Cookies 数据库读 `.10086.cn` 会话（`JSESSIONID / UID / ticketID`）→ 如果 App 不在前台就 `am force-stop` 结束它。
3. 到 `SIGN_TIME`：刷新会话 → 用会话 cookie 调 SSO `appTokenLogin` 换 H5 会话（每次换会话前清空 cookie jar）→ `markstatus` 查今日状态 → 未签则 `domark {"date":"YYYYMMDD"}` → 成功写 `signed_YYYYMMDD`。

## 七、更新

- **WebUI 内**：「更新与关于」→ 检查更新（多源镜像：gh-proxy / jsDelivr / GitHub API 等，无需 VPN，取最高版本比较）
- **KernelSU 管理器**：按 `module.prop` 的 `updateJson` 提示更新（镜像缓存可能延迟几分钟）
- **手动**：下载最新 zip → KernelSU 管理器安装 → 重启

## 八、常见问题

| 现象 | 处理 |
| --- | --- |
| 守护进程「未运行」、心跳「—」 | 等待 30 秒或重开面板；确认模块已启用并重启过手机；看 `/data/adb/cmcc_sign/log.txt` 是否有 `daemon start` |
| 登录状态「未知/无效」 | 点「检测登录」或「刷新会话」；无效时先刷新会话再看 |
| 日志 `sso fail` | 登录会话已过期：点「刷新会话」，必要时打开一下中国移动 App 登录 |
| 日志 `domark fail` 或 302→403 | 检查 `config.sh` 的 `PROVINCE/CITY` 是否为合法省份代码；v1.0.10 已修复 cookie 残留问题 |
| 日志 `extract cookie fail` | App 里没登录或 Cookies 库不存在：先在中国移动 App 里登录一次 |
| 检查更新失败 | 所有镜像网络不可达，稍后重试 |
| 面板打不开 / 卡住 | 需要 v1.0.6+；无 VPN 也应能打开（页面加载不做同步外网请求） |
| 想修改省份 | 改 `/data/adb/cmcc_sign/config.sh` 的 `PROVINCE`、`CITY` 后保存（守护每轮重新读取） |

## 九、卸载

KernelSU 管理器 → 模块 → 卸载 CMCC Daily Sign → 重启。
如需清除数据：删除 `/data/adb/cmcc_sign/`。

## 十、注意事项

- 模块只在本机读取中国移动 App 的会话 cookie，**不上传任何数据**，也不包含账号密码。
- 依赖 App 内部组件 `MyAuthService` 与 WebView Cookies 存储结构，App 大版本更新后可能需要适配。
- 默认省份代码 471/0471 对应内蒙古；其他省份用户请修改 `PROVINCE/CITY`。
- 自动化签到可能触碰服务端使用规则，请自行评估使用。
