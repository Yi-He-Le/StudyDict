# 轻词典 StudyDict

基于 HarmonyOS（ArkTS + ArkUI）重构网易有道词典核心业务的课程大作业工程。

- 课程：《鸿蒙应用开发》期末大作业
- 学号 / 姓名：2024030202034 / 何佳乐
- 开发环境：DevEco Studio 5.0.13.240，HarmonyOS SDK 5.0.5(17)，API 17，Stage 模型
- 包名：com.hejiale.dictapp
- 工程路径：`D:\StudyDict`（必须为纯英文路径）

## 一、如何运行

1. DevEco Studio → File → Open，选择本目录（`D:\StudyDict`）。
   > 注意：DevEco Studio 与 hvigor 均不允许工程路径含中文字符，否则会报 `contain chinese characters`。
2. 等待 Sync 完成。工程无第三方依赖，**不需要**执行 `ohpm install`。
3. File → Project Structure → Signing Configs，勾选 *Automatically generate signature*
   （需登录华为开发者账号，用于生成调试签名）。
4. Device Manager 启动一个 Phone 模拟器。
5. 选中 `entry` 模块，点击 Run 'entry'。

首次启动会自动创建 `dict.db` 并建表，并写入 3 条示例生词，可直接演示。

## 二、可选：启动自建 Mock 接口

不启动 Mock 服务时，全部功能仍可演示（在线释义自动降级为本地词库）。若需演示"在线释义"与"网络失败降级"：

```bash
cd mock-server
node server.js
# Mock dict server running at http://localhost:3000
curl "http://localhost:3000/api/word?w=abandon"
```

也可以直接双击 `mock-server/start-mock.bat`。模拟器内访问宿主机使用 `10.0.2.2`，应用默认接口地址已预置为
`http://10.0.2.2:3000`；若模拟器不支持该地址，可在「设置 → Mock 接口地址」改为宿主机局域网 IP。

## 三、可选：配置 DeepSeek AI

「我的 → 设置 → AI 能力（DeepSeek）」中填写自己的 DeepSeek API Key（`sk-` 开头）并点「保存并测试连接」。
Key 只保存在本机首选项，不随工程提交。未配置 Key 或网络异常时，AI 助手与词条 AI 讲解自动降级为
「离线演示模式」（基于本地词库生成结构化讲解），不影响其他功能。

## 四、目录说明

```
AppScope/                  应用级配置（bundleName、版本、图标）
entry/src/main/
├── module.json5           两个 UIAbility + INTERNET 权限
├── ets/
│   ├── entryability/      主 UIAbility（EntryAbility）
│   ├── reviewability/     第二 UIAbility（ReviewAbility，复习中心）
│   ├── pages/             9 个页面（含 AiAssistantPage）
│   ├── view/              4 个 Tab 业务视图
│   ├── components/        8 个可复用组件（2 个文件）
│   ├── service/           10 个服务类（RDB/首选项/HTTP/文件/事件/检索/翻译/Want/DeepSeek/语音）
│   ├── workers/           WordWorker（子线程词库检索）
│   ├── model/             数据结构、444 条词库、60 条短语、备考目标
│   └── common/Theme.ets   设计令牌与日期工具
└── resources/             string/color/media/main_pages/rawfile
mock-server/server.js      自建 Mock 接口（Node 原生 http，无第三方依赖）
```

## 五、功能一览

| 模块 | 说明 |
| --- | --- |
| 查词 | 444 条本地词库（去重后）、输入联想（Worker 子线程）、每日一词（随备考目标变化）、热搜词、查询历史、音标/词性/释义/例句、🔊 语音朗读（不支持时降级提示） |
| 在线释义 | HTTP 请求 Mock 接口，成功绿色提示、404 蓝色未收录提示、网络失败红色提示并可重试，自动降级本地词库 |
| AI 学习助手 | 首页独立 AI 卡片 + 对话页：讲单词 / 自由问答 / 备考规划，多轮上下文；词条详情「AI 深度讲解」；DeepSeek API，未配 Key 离线演示 |
| 备考目标 | 四级 / 六级 / 考研 / 雅思 / 托福 / 通用六类目标（词书）切换，联动首页每日一词、建议词量与我的页徽标 |
| 翻译 | 英中双向、单词词典卡片、句子逐词对照、拼写错误检测与提示（不自动纠错）、相近词推荐、翻译历史持久化 |
| 生词本 | 收藏、掌握标记、复习次数、筛选、删除、CSV 导出与读回 |
| 复习中心 | 独立 UIAbility、卡片翻转自测、计时、掌握率统计 |
| 每日一句 | 首页轮播（4 条） |
| 设置 | 首选项持久化（10 个键），重启后恢复：自动发音、自动收藏、每日目标、词典源、接口地址、备考目标、AI Key/模型 |

## 六、教材功能技巧覆盖

17 项开发要求全部完成（要求为严格超过 1/2，即 ≥9 项），逐项实现位置与验证方式见
《2024030202034_何佳乐_轻词典_功能覆盖对照表》；另有 AI 助手、备考目标、拼写检测、语音朗读等扩展实现，
详见《项目说明文档》8.18–8.20。

## 七、来源与声明

- 工程基于 DevEco Studio 官方 Empty Ability 模板创建，未使用开源仓库代码。
- 未引入任何第三方依赖（`oh-package.json5` 的 dependencies 为空）。
- 内置 444 条常用词条与 60 条常用短语为本人整理编写，用于课程学习，不涉及商业词库拷贝。
- 参考对象为网易有道词典（移动端）的功能与交互，未使用其代码、接口或素材。
- AI 能力调用 DeepSeek 官方公开接口；开发过程使用了 AI 辅助工具，范围与人工验证见说明文档 12.2。
