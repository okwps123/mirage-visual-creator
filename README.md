# Mirage 阿搭视觉创作

Mirage 的 AI 实测与自动化内容视觉资产项目。以「阿搭」河狸搭建员为统一角色，维护角色身份、视觉规则、创作流程与审稿反馈。

## 项目目标

- 统一阿搭 IP 的角色识别与品牌视觉语言。
- 将内容主题转化为头像、横幅、封面、流程配图、信息图与介绍卡。
- 保持角色脸型、毛色、扁尾、马甲和橙色夹子等识别特征。
- 将有效审稿反馈沉淀为可复用规则。
- 明确区分候选/已审定、已生成/已应用、已验证/未验证。

## 目录

- SKILL.md：Mirage 阿搭视觉创作入口。
- references/：视觉规则、研究笔记、素材工作流与反馈规范。
- assets/：阿搭角色参考图、品牌图与其他视觉资产。
- scripts/：Windows 本地自动同步脚本。
- .github/workflows/：基础 Skill 元数据检查。

## 当前默认视觉风格

**暖白科技 3D 品牌风格（V1.1）**：暖白背景、淡紫几何渐变、Mirage 橙紫点缀、高质感阿搭 3D 主体、短标题、少量线性图标与充足留白。详细规范见 [references/visual-rules.md](references/visual-rules.md) 和 [风格预设](references/style-presets/warm-white-tech-3d.md)。

> [暖白科技 3D 预览文件](assets/style-references/ada-warm-white-tech-3d-v1.1.jpg)完整解码失败。恢复原图前，请按文字规范构图，不要将该文件作为生成参考或交付素材。

## Windows 自动同步

本仓库使用本地文件监听，而不是把本地文件误认为会自动出现在 GitHub 上。首次安装需要在 Windows 上运行一次安装脚本；之后脚本会监听本地 Skill 目录，检测到文件新增、修改或删除后，等待短暂静默时间，再自动提交并推送到 main。

默认本地源目录：
C:\Users\<当前用户>\.codex\skills\mirage-visual-creator

默认仓库工作目录：
C:\Users\<当前用户>\source\mirage-visual-creator

在 Windows PowerShell 中运行：

    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
    & "$env:USERPROFILE\source\mirage-visual-creator\scripts\install-auto-sync.ps1"

首次推送需要通过 Git Credential Manager 完成 GitHub 登录授权。脚本不会把 Personal Access Token 写入仓库，也不会把密钥文件同步到 GitHub。

卸载登录启动任务：

    Unregister-ScheduledTask -TaskName "MirageVisualCreatorAutoSync" -Confirm:$false

## 安全与发布

当前仓库为 Public。提交前请确认文件适合公开。脚本会排除常见密钥、凭据和环境配置文件；.gitignore 也提供额外保护。不要把 API Key、Token、Cookie、账号导出或私人数据放入 assets/ 或 references/。

## 当前导入说明

首次仓库引导已上传当前可读取的 Skill 入口文件与同步基础设施。完整 references/ 和 assets/ 需要从 Windows 本地 Skill 源目录同步；具体缺项见 IMPORT_STATUS.md。不要将缺失的源文件当作已经上传。

### 同步前预览

在 Windows 上执行 `.\scripts\auto-sync.ps1 -SourcePath D:\Skill -RepoPath D:\Mirage -Preview`，仅列出待复制的相对路径。核对后去掉 `-Preview` 才会提交并推送到 origin/main。请使用独立、干净的 main 工作副本，先确认 origin 地址和源文件内容。过滤规则无法识别普通文档中写入的隐私信息。

同步跳过相同内容和 Git 忽略的文件，不同步删除操作。存在本地改动时会停止，复制中断后请检查 `git status`，推送失败后用 `git status -sb` 核对未推送提交。运行 `.\scripts\test-sync.ps1` 通过临时本地仓库测试，无需连接 GitHub。

### 网络中断后恢复

脚本提交后在本地 `.git/mirage-pending-push` 记录提交编号和推送地址摘要。若推送失败，再次运行会先重试同一提交。监听模式每 60 秒重试，`-Preview` 只提示。工作区不干净、HEAD 或推送地址有变化时会停止推送，请检查 `git status -sb` 和远端配置。远端出现分叉时请先人工核对，脚本不会强推。

该机制仅恢复新脚本记录的提交。若已手动完成同步，请先确认远端包含该提交，再清理对应的本地记录。

### 同步图片前的检查

新增或变更的 JPEG、PNG、WebP、GIF 需要 Python 3 和 Pillow。建议在独立虚拟环境安装 `python -m pip install Pillow`，再将 `MIRAGE_PYTHON` 指向该环境的 python.exe。默认调用 PATH 中的 python，使用隔离模式，不加载用户站点包。仅同步文字时无需 Pillow。

预览和实际同步都会检查扩展名、完整解码和每一帧。单个文件最多 1000 帧且总帧像素不超过 2 亿，另受 Pillow 自身限制。发现无效图片时该批次不会开始复制。复制后再次比较 SHA-256，如源文件中途变化会停止提交，请检查工作区。已存在且未变化的旧图不自动复查或修复。

单独检查图片可运行 `python -I scripts/verify-image.py path/to/image.jpg`，通过后输出 SHA-256。测试脚本只使用临时本地仓库，模拟损坏图片时预期会看到一次失败提示。

图片按路径长度分批交给同一个 Python 进程，减少重复启动。直接使用 `python -I scripts/verify-image.py first.png "second cover.jpg"` 可按输入顺序获得每张图的哈希。若命令退出码非零，请丢弃该批已输出的哈希，检查错误对应的文件。
