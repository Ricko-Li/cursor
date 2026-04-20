# Mac Termius 终端乱码解决方案

## 问题描述

在 Mac 上使用 Termius SSH 客户端连接服务器时，终端显示乱码（中文或特殊字符无法正常显示）。

常见表现：
- 中文显示为 `???` 或方块字符
- 命令行提示符出现奇怪符号
- `vim` / `nano` 编辑中文文件时内容错乱
- `ls` 显示中文文件名为乱码

## 原因分析

乱码通常由以下原因引起：

1. **服务器 locale 未正确配置** — 服务器未设置 UTF-8 编码
2. **Termius 终端编码设置不匹配** — 客户端与服务器编码不一致
3. **SSH 连接未转发 locale 环境变量** — `LANG` / `LC_*` 变量未传递到远程服务器
4. **服务器缺少中文 locale** — 系统未安装或未生成 `zh_CN.UTF-8`

## 解决方案

### 方案一：配置 Termius 客户端编码（推荐）

1. 打开 Termius → 进入对应主机的设置
2. 点击 **Terminal** 选项卡
3. 将 **Character Encoding** 设为 `UTF-8`
4. 将 **Terminal Type** 设为 `xterm-256color`
5. 保存并重新连接

### 方案二：修复服务器端 locale 配置

在服务器上执行以下命令检查当前 locale：

```bash
locale
```

如果输出不是 `UTF-8` 相关的值，需要修复。

#### Ubuntu / Debian 系统

```bash
# 安装中文语言包
sudo apt-get update
sudo apt-get install -y locales

# 生成 UTF-8 locale
sudo locale-gen en_US.UTF-8
sudo locale-gen zh_CN.UTF-8

# 设置默认 locale
sudo update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
```

#### CentOS / RHEL / Fedora 系统

```bash
# CentOS 7
sudo yum install -y glibc-common
sudo localedef -i zh_CN -c -f UTF-8 zh_CN.UTF-8

# CentOS 8+ / Fedora
sudo dnf install -y glibc-langpack-zh langpacks-zh_CN
```

#### Arch Linux 系统

```bash
# 编辑 /etc/locale.gen，取消 en_US.UTF-8 和 zh_CN.UTF-8 的注释
sudo sed -i 's/#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
sudo sed -i 's/#zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen
sudo locale-gen
```

### 方案三：在 Shell 配置文件中设置环境变量

将以下内容添加到 `~/.bashrc`（Bash）或 `~/.zshrc`（Zsh）：

```bash
export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export LC_CTYPE=en_US.UTF-8
```

如果需要中文界面：

```bash
export LANG=zh_CN.UTF-8
export LC_ALL=zh_CN.UTF-8
export LC_CTYPE=zh_CN.UTF-8
```

保存后执行：

```bash
source ~/.bashrc   # 或 source ~/.zshrc
```

### 方案四：配置 SSH 客户端转发 locale

在 Mac 本地的 `~/.ssh/config` 文件中添加：

```
Host *
    SendEnv LANG LC_*
```

同时确保服务器端 `/etc/ssh/sshd_config` 中有：

```
AcceptEnv LANG LC_*
```

修改后重启 SSH 服务：

```bash
sudo systemctl restart sshd
```

### 方案五：Termius 特定设置

如果以上方案仍不生效，尝试在 Termius 中：

1. **Settings → Terminal → Font** — 选择支持中文的字体（如 `Noto Sans Mono CJK`、`PingFang SC`、`Menlo`）
2. **Settings → Terminal → Scrollback** — 适当增大回滚缓冲区
3. 在主机配置的 **Startup Script** 中添加：
   ```bash
   export LANG=en_US.UTF-8
   export TERM=xterm-256color
   ```

## 快速诊断脚本

可以在服务器上运行项目中提供的诊断脚本来快速定位问题：

```bash
bash scripts/fix-termius-encoding.sh --check
```

修复问题：

```bash
bash scripts/fix-termius-encoding.sh --fix
```

## 验证修复

修复后运行以下命令验证：

```bash
# 检查 locale 设置
locale

# 测试中文显示
echo "中文测试 Chinese Test 日本語テスト"

# 测试特殊字符
echo "├── └── │ ● ◆ ★ ✓ ✗"

# 检查终端编码
echo $LANG
echo $LC_ALL
```

如果所有字符正确显示，说明问题已解决。

## 常见问题

### Q: 修改 locale 后需要重启服务器吗？
A: 不需要重启服务器，但需要**重新建立 SSH 连接**。断开 Termius 连接后重新连接即可。

### Q: 设置 `LANG=en_US.UTF-8` 还是 `zh_CN.UTF-8`？
A: 如果只需要正确显示中文但界面保持英文，用 `en_US.UTF-8`。如果需要系统消息也显示中文，用 `zh_CN.UTF-8`。

### Q: Termius 和 iTerm2 / Terminal.app 表现不同？
A: 不同终端模拟器对编码的默认处理方式不同。macOS 自带的 Terminal.app 和 iTerm2 默认使用 UTF-8，而 Termius 可能需要手动配置。
