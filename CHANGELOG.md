# 更新日志

## v1.0.17

- 回滚 v1.0.16 的“登录失效时每 3 分钟自动刷新（会拉起 App 点击）”项：使用手机时反复弹出中国移动 App，打扰正常使用
- 自动流程恢复为**纯静默**：只做 SSO 校验、App 后台服务刷新、以及仅屏幕熄灭时的拉起尝试（不亮屏、不点击）
- `ui_tap_refresh` 保留但默认不启用，需在 `config.sh` 设置 `ALLOW_UI_TAP=1` 才会在登录失效时自动打开 App 点击「天天领奖」
- 失效时请按文档流程手动操作：打开 App → 搜索签到进入页面 → 检测登录 → 刷新会话 → 立即签到

## v1.0.16

- 登录状态失效且屏幕亮着、未锁屏时：守护每 3 分钟自动尝试刷新一次（最多连续 3 次），成功后清零计数；避免等 30 分钟才恢复
- 自动刷新成功实测：`ui tap: webview session refreshed` → cookie 更新 → SSO 成功 → `refresh rc=0`

## v1.0.15

- 自动 UI 刷新更稳：打开 App 首页后轮询 uiautomator dump 最多 16 秒，等首页出现「天天领奖」入口再点击（冷启动慢时不再直接失败）

## v1.0.14

- 新增自动 UI 操作：登录失效时，若**屏幕亮着且未锁屏**，模块自动打开 App 首页 → 用 uiautomator 找到「天天领奖」入口 → input tap 点进去 → H5 页触发重新登录刷新 cookie → SSO 校验 → force-stop App
- 实测：`input tap 天天领奖` 能打开 CommonHtml5Activity 并刷新 JSESSIONID/UID/ticketID；之后 SSO 成功
- 限制：安全锁屏（密码/指纹）状态下系统不允许自动解锁和点击，因此锁屏时无法自动完成；需至少解锁一次（或屏幕亮着时模块自动做）
- 该流程会短暂打开中国移动 App（约 10~15 秒）然后自动关闭，但不再需要手动去点

## v1.0.13

- 修复查看日志时每 5 秒自动被拉回最底部：现在只有原本就在底部（或首次加载）才自动滚到底；向上翻看时保持当前位置
- WebUI「登录/刷新监测」下新增提示：登录失效时打开 App → 搜索「签到」进入页面 → 检测登录 → 刷新会话 → 立即签到
- 代号调试：熄屏拉起 App 刷新若 70 秒内没拿到新 cookie，日志记录 `app launch: refresh timeout`（便于排查）
- 说明：实测单纯打开 App 首页不一定触发 WebView 登录（有时要进入 App 内的「签到」H5 页面），所以自动刷新不保证 100%；失效时请走上面手动流程

## v1.0.12

- 修复「session refresh failed（cookie 提取失败）」后不走 App 拉起流程：`refresh / check / sign` 改为统一 `ensure_login()`，只要 SSO 校验失败（无论 Cookie 提取失败还是会话过期）都在**屏幕熄灭**时自动拉起 App 主界面刷新 WebView 会话
- 拉起前先检查 `/data/user/0/.../Cookies` 可读；设备重启后未解锁（CE 存储锁定）时直接跳过，不空等
- 拉起 App 刷新成功会写日志 `app launch: webview session refreshed`
- 说明：重启后需至少解锁一次屏幕，守护才能读到 App 数据；屏亮时不拉起 App（不打扰），熄屏后自动补

## v1.0.11

- 修复「登录还是会过期」：WebView 会话（JSESSIONID/UID/ticketID）只能由 App 内 H5 页面自动登录刷新，单靠 `MyAuthService` 无法续期
  - 当 SSO 校验失败且**屏幕已熄灭**时，`refresh` / `sign` / `check` 自动启动 App 主界面（`StartPageActivity`，约 40 秒）触发 H5 自动登录，重新提取 cookie → SSO 校验 → `am force-stop` 结束 App
  - 屏幕亮着时不会启动 App，避免打断用户；等屏幕熄灭后由下一轮守护自动补做
  - 若启动过程中把屏幕点亮，会自动 `input keyevent 26` 关屏
- 白天屏幕常亮期间登录状态可能显示无效（属正常，不打扰用户）；熄屏后会自动恢复

## v1.0.10

- 修复 v1.0.9 的 shell 引号错误（`"provinceCode":"$PROVINCE"` 未展开成变量值，导致仍被判省份不合法）；现在 `provinceCode/cityCode` 正确取 `config.sh` 的 `PROVINCE/CITY`（默认 471/0471）
- 修复签到/检测失败返回 302 → `notice/403`：每次 `sso_login` 前清空 cookie jar，避免之前残留的旧 `QWHD_SESSION_TOKEN` 被带上导致被拒；实测清空后 `markstatus` 返回 SUCCESS，签到流程 rc=0

## v1.0.9

- 修复签到失败（`domark fail` 空响应 / 302 到 `notice/403`、`netNonsupport`）：SSO 请求的 `provinceCode/cityCode` 必须是合法省份代码（实测 999 会报“省份参数不合法”并触发页面跳转）
  - `provinceCode/cityCode` 改为从 `config.sh` 读取 `PROVINCE` / `CITY`，默认 471 / 0471
  - `userCheckId` 实测不校验（占位 deadbeef 可通过），保留占位；`carrierOperator` 用 002
  - 其他省份用户在 `config.sh` 里设置自己的 `PROVINCE=xxx` 和 `CITY=xxxx`

## v1.0.8

- 修复页面读取不到完整内容（守护状态/心跳/登录状态不显示、日志只显示最后一行、当前版本不显示、保存签到时间后读回失败）：改用 kernelsu 官方库同款回调 API `ksu.exec(cmd, options, callback)` 获取完整 stdout
  - 原来用的单参 `ksu.exec(cmd)` 只返回 stdout 的最后一行，导致多行文件（status.env / config.sh / module.prop / log.txt）只解析到最后一行
  - 同步修复：错误码 errno 现在通过回调真实返回，按钮操作与保存设置的失败判断也准确了

## v1.0.7

- 修复重启后守护进程未启动：`service.sh` 不再只用 `kill -0 <pid>` 判断（重启后 PID 被别的进程复用会误判为已运行），改为检查 `/proc/<pid>/cmdline` 是否为 `cmcc_sign/daemon`；守护自己写 `daemon.pid`
- 修复「检查更新」失败：版本抓取与聚合移到 `update_check.sh`（curl + grep/sed + sort -V 取最高），页面只读取很小的 `upd_ver` / `upd.done` 文件，避免 WebUI 桥大段 stdout 解析问题；新增 `update_check.sh` 打包进 zip
- `module.prop` / `update.json` 版本升至 1.0.7

## v1.0.6

- 更新检测新增 GitHub Tags Atom 源（`github.com/.../tags.atom` 经 gh-proxy），可即时拿到最新 tag，不依赖镜像缓存；XML 与 JSON 源统一按版本号取最高
- 修复多源聚合中 XML atom feed 的解析

## v1.0.5

- WebUI 更新检测改为多源抓取并取最高版本（jsDelivr @latest、gh-proxy raw、ghproxy、GitHub Tags API、raw 兜底），避免单个镜像缓存旧版导致误报
- `module.prop` 的 `updateJson` 改用 gh-proxy raw 镜像（免 VPN 可访问，缓存约数分钟）

## v1.0.4

- 更新检测/管理器更新源改用 jsDelivr `@latest`（免 VPN 直连、跟随最新 tag），镜像顺序调整
- `update.json` 的 `zipUrl` 指向 v1.0.4 包，`changelog` 改用 jsDelivr 链接

## v1.0.3

- 修复不挂 VPN 时配置面板打不开：页面打开时不再同步请求 GitHub（KernelSU 的 `ksu.exec` 是同步阻塞调用，原自动检查会卡住首屏约 15 秒）
- 更新检测改为后台进程抓取 + 轮询结果，并改用无需 VPN 的镜像（gh-proxy / ghproxy / jsDelivr），raw.githubusercontent 作为最后后备
- `module.prop` 的 `updateJson` 与 `update.json` 的 `zipUrl` / `changelog` 改为可直连镜像

## v1.0.2

- 新增 GitHub 更新检测：WebUI 内可检查最新版本；`module.prop` 增加 `updateJson`，KernelSU 管理器可提示更新
- 新增仓库地址与作者署名（作者：Suyaner，仓库：https://github.com/Suyaner/cmcc-daily-sign）
- 状态文件 `status.env` 中 `daemon_ver` 更新为 1.0.2

## v1.0.1

- 新增 iOS 风格 WebUI 配置页（运行状态、登录/刷新监测、日志、设置）
- 支持自定义每日签到时间与会话刷新间隔
- 修复 Cookie 提取匹配、模块脚本路径问题
