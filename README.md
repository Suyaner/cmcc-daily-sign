# 中国移动 App 自动签到（KernelSU 模块）

[使用说明（USAGE.md）](USAGE.md)

为「中国移动」App 提供每日自动签到的 KernelSU 模块：**无界面、不亮屏、无常驻 App**，内置 iOS 风格 WebUI 配置页。

> 模块版本：v1.0.16 · 作者：Suyaner · https://github.com/Suyaner/cmcc-daily-sign

## 功能

- 每日定时自动签到（默认 `00:01`，可自定义）
- 后台静默刷新登录会话（调用 App 的 `MyAuthService`，不弹界面、不切前台）
- 登录状态监测、刷新状态监测、运行状态心跳
- 日志查看（WebUI 内实时刷新）
- 每日签到时间、会话刷新间隔均可自定义
- WebUI 配置页（在 KernelSU 管理器模块页点「打开」）
- GitHub 更新检测（WebUI 内「检查更新」，以及 `module.prop` 的 `updateJson` 供 KernelSU 管理器检测更新）

## 环境要求

- KernelSU（已 root）
- 手机已安装「中国移动」App 并保持登录状态
- Android 10 及以上（需系统自带 `curl` / `toybox`）

## 安装

1. 下载仓库中的 `dist/CMCC_Daily_Sign_v1.0.16.zip`，或自行执行 `./build.sh` 打包
2. KernelSU 管理器 → 模块 → 安装
3. 重启手机
4. 模块页点「打开」进入 WebUI

> Magisk 用户：`service.sh` 仍会开机运行，但 Magisk 管理器没有内置 WebUI，需要 MMRL 等支持 WebUI 的管理器才能打开配置页。

## 使用

### 首次使用 / 登录状态失效时（重要）

1. 手动启动中国移动 App，在 App 里搜索「签到」，进入签到页面
2. 回到模块 WebUI，点 **检测登录**
3. 点 **刷新会话**，确认 **登录状态** 显示为 **有效**
4. 点 **立即签到**
5. 返回页面看 **今日签到 / 上次签到** 确认是否成功
6. 成功后即配置完成，之后每天会自动签到

> 切勿随意更新中国移动 App：模块依赖 App 内部组件与接口，App 更新后可能失效。
> 切换账号后需重新登录 App 并重复上述操作。

WebUI 页面包含：

| 区块 | 内容 |
| --- | --- |
| 运行状态 | 守护进程状态（心跳）、上次心跳、今日签到、上次签到 |
| 登录 / 刷新监测 | 登录状态（有效/无效/未知）、上次检测、上次刷新及结果、刷新间隔 |
| 操作 | 检测登录、刷新会话、立即签到 |
| 设置 | 每日签到时间（默认 00:01）、会话刷新间隔（分钟，默认 30，范围 5–1440） |
| 日志 | 最近日志，支持刷新 / 清空 |
| 更新与关于 | 当前版本、最新版本（GitHub 检查）、作者、仓库地址、检查更新 / 查看新版本 |

### 配置与状态文件

- `/data/adb/cmcc_sign/config.sh`
  ```sh
  SIGN_TIME=00:01
  REFRESH_INTERVAL=30
  PROVINCE=471
  CITY=0471
  ```
  `PROVINCE` / `CITY` 为手机号归属省份/城市代码（和官方 App 传入的 `provinceCode/cityCode` 一致）；其他省份请改成自己的，否则接口会报“省份参数不合法”。
- `/data/adb/cmcc_sign/status.env`：心跳、登录与刷新状态、上次签到结果
- `/data/adb/cmcc_sign/log.txt`：运行日志

## 工作原理

1. `am start-service` 启动 App 的 `com.water.richprocess.MyAuthService`，让 App 在后台自动刷新登录会话（不是 Activity，不亮屏、不切前台）
2. 用 `toybox strings` 从 App 的 WebView Cookies 数据库提取 `.10086.cn` 会话（`JSESSIONID` / `UID` / `Comment` / `ticketID`）
3. 若 App 不在前台，`am force-stop` 结束 App，避免后台常驻
4. 用该会话 cookie 调用 SSO 接口换取 H5 会话，再调用签到接口 `domark` 完成签到
5. 守护进程每 30 秒更新心跳，按设置的时间/间隔执行

## 代码结构

```
module.prop      模块信息
service.sh       开机启动守护进程（KernelSU/Magisk）
daemon.sh        调度：心跳、按间隔 refresh、到点 sign
cmcc_sign.sh     中国移动业务：refresh / check / sign
update_check.sh  GitHub 多源版本检测（取最高版本写 upd_ver）
common.sh        公共库：配置、状态、日志、会话刷新、SSO、API
webroot/index.html  iOS 风格 WebUI 配置页
build.sh         打包脚本
```

后续扩展其他 App 自动签到：新增一个 `xxx_sign.sh`（实现 `refresh` / `check` / `sign` 三个模式），在 `daemon.sh` 里按同样方式调度，并在 `webroot/index.html` 增加对应分区即可；配置、状态、日志格式可复用 `common.sh`。

## 兼容性与说明

- 仅在本机读取 App 会话 cookie，不上传任何数据、不包含账号密码
- 依赖 App 内部组件 `com.water.richprocess.MyAuthService` 及 WebView Cookies 存储格式，App 大版本升级后可能需要适配
- 活动页 ID、`channelId`、UA 中的 App 版本号（`12.5.6`）为当前版本取值，不同版本/地区可能需要调整
- 如签到失败，可查看 `/data/adb/cmcc_sign/log.txt` 中的 `sso fail` / `extract cookie fail`

## 更新检测

- WebUI：「更新与关于」区块检查更新（`update_check.sh` 后台抓取 gh-proxy 的 GitHub Tags Atom、jsDelivr `@latest`、gh-proxy raw、ghproxy、gh-proxy 的 Tags API、raw 兜底，用 grep/sed/sort -V 取最高版本写入 `upd_ver`；页面只轮询小文件；无需 VPN；超时约 30 秒），显示「已是最新 / 有新版本 / 检查失败」，有新版本时出现「查看新版本」按钮；打开页面本身不发起外部请求，不挂 VPN 也能立即显示面板
- KernelSU 管理器：`module.prop` 中的 `updateJson` 指向 `https://gh-proxy.com/https://raw.githubusercontent.com/Suyaner/cmcc-daily-sign/main/update.json`（免 VPN 可达，镜像缓存约数分钟）；`update.json` 的 `zipUrl` 走 gh-proxy 镜像下载
- 发布新版本的流程：
  1. 修改 `module.prop` 的 `version` 和 `versionCode`
  2. 修改 `update.json` 的 `version`、`versionCode`、`zipUrl`（指向 `dist/` 中的新 zip）
  3. 运行 `./build.sh`，把新 zip 放进 `dist/`
  4. 更新 `CHANGELOG.md`
  5. `git add -A && git commit -m "Release vX.Y.Z" && git tag vX.Y.Z && git push && git push --tags`

## 作者与仓库

- 作者：Suyaner
- 仓库：https://github.com/Suyaner/cmcc-daily-sign

## License

MIT
