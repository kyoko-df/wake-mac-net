# wake-mac-net

通过 Wake-on-LAN 远程唤醒 Mac，并自动点亮屏幕。

## 功能

- 发送 Wake-on-LAN 魔术包唤醒目标 Mac
- 等待 SSH 服务可用
- 通过 SSH 执行 `caffeinate` 保持屏幕唤醒

## 前置条件

目标 Mac 需要开启以下设置：

1. **Wake for network access**（系统设置 → 电池 → 选项）
2. **Remote Login (SSH)**（系统设置 → 通用 → 共享 → 远程登录）

## 使用方法

```bash
./wake-mac.sh -m <MAC地址> -a <IP地址> -u <SSH用户名> [选项]
```

### 必需参数

| 参数 | 说明 |
|------|------|
| `-m` | 目标 Mac 的 MAC 地址，如 `AA:BB:CC:DD:EE:FF` |
| `-a` | 目标 Mac 的局域网 IP 地址 |
| `-u` | SSH 用户名 |

### 可选参数

| 参数 | 说明 | 默认值 |
|------|------|--------|
| `-p` | Wake-on-LAN UDP 端口 | 9 |
| `-w` | 等待 SSH 可用的秒数 | 90 |
| `-t` | 保持屏幕唤醒的秒数 | 60 |
| `-s` | SSH 端口 | 22 |
| `-n` | 仅发送魔术包，跳过 SSH/屏幕唤醒 | - |
| `-h` | 显示帮助 | - |

## 示例

```bash
# 基本用法
./wake-mac.sh -m AA:BB:CC:DD:EE:FF -a 192.168.1.23 -u alice

# 使用连字符格式的 MAC 地址
./wake-mac.sh -m AA-BB-CC-DD-EE-FF -a 192.168.1.23 -u alice -t 120

# 仅发送 Wake-on-LAN 包（不连接 SSH）
./wake-mac.sh -m AA:BB:CC:DD:EE:FF -a 192.168.1.23 -u alice -n
```

## 注意事项

- 运行脚本的主机必须与目标 Mac 在同一局域网内
- 需要配置 SSH 密钥认证，无需密码登录
- MAC 地址支持冒号 `:` 或连字符 `-` 分隔格式
