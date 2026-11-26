#!/usr/bin/env bash
# AutoDL 实例内一键初始化：拉 ComfyUI + 装依赖 + 配置数据盘模型路径
# 用法: bash setup.sh
set -euo pipefail

COMFYUI_ROOT="${COMFYUI_ROOT:-/root/ComfyUI}"
DATA_DISK="${AUTODL_DATA_DISK:-/root/autodl-tmp}"
PY="${PYTHON_BIN:-python}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() { printf '[setup] %s\n' "$*"; }
die() { printf '[setup] ERROR: %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git 未安装"
command -v "$PY" >/dev/null 2>&1 || die "python 未找到: $PY"

# 1) 主程序
if [[ ! -f "$COMFYUI_ROOT/main.py" ]]; then
  log "克隆 ComfyUI -> $COMFYUI_ROOT"
  git clone --depth 1 https://github.com/Comfy-Org/ComfyUI.git "$COMFYUI_ROOT"
else
  log "ComfyUI 已存在，跳过克隆"
fi

# 2) 依赖
log "安装 Python 依赖"
"$PY" -m pip install --no-cache-dir -r "$COMFYUI_ROOT/requirements.txt"

# 3) 数据盘目录（用 extra_model_paths.yaml 挂载，不改动仓库自带目录）
MODEL_BASE="$DATA_DISK/ComfyUI"
for d in checkpoints loras vae controlnet clip_vision embeddings \
         upscale_models diffusion_models text_encoders output input; do
  mkdir -p "$MODEL_BASE/$d"
done
log "数据盘目录就绪: $MODEL_BASE"

# 4) 模型路径配置（仓库内运行用相对路径；镜像内运行时配置文件可能已就位）
CONFIG_SRC="$SCRIPT_DIR/../config/extra_model_paths.yaml"
if [[ -f "$CONFIG_SRC" ]]; then
  cp -f "$CONFIG_SRC" "$COMFYUI_ROOT/extra_model_paths.yaml"
  log "已写入 $COMFYUI_ROOT/extra_model_paths.yaml"
elif [[ -f "$COMFYUI_ROOT/extra_model_paths.yaml" ]]; then
  log "extra_model_paths.yaml 已存在，跳过"
else
  die "缺少配置文件: $CONFIG_SRC"
fi

# 5) 可选插件（默认不装，需要时 INSTALL_MANAGER=1 bash setup.sh）
if [[ "${INSTALL_MANAGER:-0}" == "1" ]]; then
  mgr="$COMFYUI_ROOT/custom_nodes/ComfyUI-Manager"
  if [[ ! -d "$mgr/.git" ]]; then
    log "安装 ComfyUI-Manager"
    git clone --depth 1 https://github.com/Comfy-Org/ComfyUI-Manager.git "$mgr" \
      || log "ComfyUI-Manager 安装失败，可稍后手动安装"
  fi
fi

log "完成。下一步: bash $SCRIPT_DIR/start.sh"
