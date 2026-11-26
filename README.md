# ComfyUI on AutoDL

用于 **AutoDL / AutoDL.Art 镜像发布** 的 ComfyUI 部署仓库。提供 Dockerfile、实例内一键初始化脚本和一键启动脚本；在 AutoDL 上保存镜像后，把本仓库地址填到镜像发布页的 GitHub 项目字段即可。

**仓库地址**：https://github.com/616tree/comfyui-autodl

## 环境规格

| 项目 | 版本 / 说明 |
| --- | --- |
| ComfyUI | Comfy-Org/ComfyUI（master 最新） |
| PyTorch | 2.8.0 |
| CUDA | 12.8 |
| Python | 3.12 |
| 基础镜像 | `pytorch/pytorch:2.8.0-cuda12.8-cudnn9-devel` |
| 默认端口 | 6006（AutoDL 自定义服务默认端口，占用时自动 +1） |
| 模型目录 | `/root/autodl-tmp/ComfyUI/models`（数据盘） |

## 仓库结构

```
.
├── Dockerfile                        # 构建可发布的 ComfyUI 镜像
├── config/
│   └── extra_model_paths.yaml        # 模型/输出指向数据盘
├── scripts/
│   ├── setup.sh                      # 一键初始化：拉代码 + 装依赖 + 配路径
│   └── start.sh                      # 一键启动：显存自适应 + 端口探测 + 自检
├── .dockerignore
└── .gitignore
```

## 方案 A：在 AutoDL 实例内直接部署（推荐）

适合"租一台机器 → 配好环境 → 保存镜像"的发布流程，不需要本地装 Docker。

```bash
# 1) 拉本仓库到实例（在 AutoDL 终端执行）
git clone https://github.com/616tree/comfyui-autodl.git /root/comfyui-autodl
cd /root/comfyui-autodl

# 2) 一键初始化
bash scripts/setup.sh

# 3) 一键启动
bash scripts/start.sh
```

看到 `[start] ComfyUI 就绪 -> http://127.0.0.1:6006` 即部署成功。

> 可选：安装 ComfyUI-Manager → `INSTALL_MANAGER=1 bash scripts/setup.sh`

## 方案 B：用 Dockerfile 自行构建

```bash
docker build -t comfyui-autodl:latest .
docker run -d --gpus all -p 6006:6006 \
  -v /root/autodl-tmp/ComfyUI:/root/autodl-tmp/ComfyUI \
  comfyui-autodl:latest
```

构建完成后同样可以在 AutoDL 上保存为平台镜像再发布。

## 发布镜像到 AutoDL.Art

1. 在 AutoDL 实例中按方案 A 部署并验证 ComfyUI 可访问。
2. **关机**实例 → 控制台选择 **保存镜像**。
3. 打开发布页：<https://www.autodl.art/publish/image?username=xiaoqian>
4. 填写镜像名称、简介、环境说明；**GitHub 项目地址填本仓库 URL**。
5. 提交审核。审核通过后其他用户租机加载该镜像，即可直接运行 ComfyUI。

> AutoDL.Art 的镜像定义：能运行某个 GitHub 项目代码所需的 Docker 环境，来源于用户在 AutoDL 上保存的镜像。因此仓库必须包含可复现的部署代码（本仓库已提供）。

## 访问 ComfyUI

- **AutoDL 自定义服务**：实例控制台开启自定义服务，映射容器端口 `6006`，用平台给出的公网地址访问。
- **SSH 隧道**：本地执行 `ssh -L 6006:127.0.0.1:6006 root@<实例地址> -p <端口>`，浏览器打开 `http://127.0.0.1:6006`。

## 模型与输出

模型统一放在数据盘，通过 `extra_model_paths.yaml` 挂载，重装/换镜像不丢模型：

```
/root/autodl-tmp/ComfyUI/
├── models/
│   ├── checkpoints/       # SDXL / Flux 主模型
│   ├── diffusion_models/  # Flux UNet
│   ├── text_encoders/     # CLIP / T5
│   ├── vae/
│   ├── loras/
│   ├── controlnet/
│   ├── clip_vision/
│   ├── embeddings/
│   └── upscale_models/
├── output/
└── input/
```

## 运维

```bash
# 查看日志
tail -f /root/comfyui.log

# 停止
kill "$(cat /root/comfyui.pid)"

# 换端口启动（如 6008）
COMFYUI_PORT=6008 bash scripts/start.sh
```

## 常见问题

**Q：启动脚本报 `未找到 main.py`** —— 先执行 `bash scripts/setup.sh`。

**Q：显存够但很慢** —— 检查 `nvidia-smi` 是否有其他进程占卡；显存 <40G 时脚本自动启用 `--lowvram`，可在 `start.sh` 中按需调整阈值。

**Q：模型放在数据盘后 WebUI 看不到** —— 确认 `extra_model_paths.yaml` 已复制到 ComfyUI 根目录，且 `base_path` 与数据盘挂载点一致。

**Q：端口访问不通** —— 确认使用了 `--listen 0.0.0.0`（脚本已默认设置），并在 AutoDL 控制台正确开启了自定义服务。
