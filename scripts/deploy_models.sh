#!/usr/bin/env bash
# 在 AutoDL 实例中一键部署 MOSS-Image / MiniMax H3 / Krea2 模型与依赖节点
# 用法:
#   bash scripts/deploy_models.sh              # 三个都装
#   MODELS="h3 krea2" bash scripts/deploy_models.sh   # 只装指定模型
#   HF_TOKEN=hf_xxx bash scripts/deploy_models.sh     # Krea2 为 gated 模型，需 token
set -euo pipefail

COMFYUI_ROOT="${COMFYUI_ROOT:-/root/ComfyUI}"
DATA_DISK="${AUTODL_DATA_DISK:-/root/autodl-tmp}"
CACHE_DIR="$DATA_DISK/models-cache"
MODELS="${MODELS:-moss h3 krea2}"
PY="${PYTHON_BIN:-python}"

log() { printf '[deploy] %s\n' "$*"; }
warn() { printf '[deploy] WARN: %s\n' "$*" >&2; }
die() { printf '[deploy] ERROR: %s\n' "$*" >&2; exit 1; }

[[ -d "$COMFYUI_ROOT" ]] || die "未找到 ComfyUI: $COMFYUI_ROOT，请先执行 setup.sh"
command -v "$PY" >/dev/null 2>&1 || die "python 未找到: $PY"

mkdir -p "$CACHE_DIR"
for d in diffusion_models text_encoders vae loras embeddings checkpoints; do
  mkdir -p "$COMFYUI_ROOT/models/$d"
done

log "检查依赖 huggingface_hub"
"$PY" -m pip install --no-cache-dir -q -U "huggingface_hub[cli]" || die "huggingface_hub 安装失败"

# 从缓存仓库中把权重软链到 ComfyUI 模型目录，按文件名自动分类
link_weights() {
  local repo_dir="$1" n=0
  while IFS= read -r -d '' f; do
    local name base category
    name="$(basename "$f")"
    base="${name%.*}"
    case "$base" in
      *vae*)        category="vae" ;;
      *text_encoder*|*clip*|*t5*|*qwen*) category="text_encoders" ;;
      *lora*)       category="loras" ;;
      *embed*)      category="embeddings" ;;
      *)            category="diffusion_models" ;;
    esac
    ln -sfn "$f" "$COMFYUI_ROOT/models/$category/$name"
    n=$((n+1))
  done < <(find "$repo_dir" -type f \( -name '*.safetensors' -o -name '*.gguf' -o -name '*.bin' \) -print0)
  log "链接 $n 个权重文件 -> $COMFYUI_ROOT/models/"
}

download_repo() {
  local repo="$1" dest="$CACHE_DIR/$(echo "$repo" | tr '/' '_')"
  log "下载 $repo -> $dest"
  "$PY" - "$repo" "$dest" <<'PYEOF'
import os, sys
from huggingface_hub import snapshot_download
repo, dest = sys.argv[1], sys.argv[2]
token = os.environ.get("HF_TOKEN") or None
snapshot_download(repo_id=repo, local_dir=dest, token=token,
                  allow_patterns=["*.safetensors", "*.gguf", "*.bin", "*.json", "*.txt"])
PYEOF
}

install_nodes() {
  local nodes_dir="$COMFYUI_ROOT/custom_nodes"
  mkdir -p "$nodes_dir"
  log "安装依赖节点 KJNodes / TaiYang_MultiImage"
  [[ -d "$nodes_dir/ComfyUI-KJNodes/.git" ]] || git clone --depth 1 https://github.com/kijai/ComfyUI-KJNodes.git "$nodes_dir/ComfyUI-KJNodes"
  [[ -d "$nodes_dir/TaiYang_MultiImage/.git" ]] || git clone --depth 1 https://github.com/winchao110/TaiYang_MultiImage.git "$nodes_dir/TaiYang_MultiImage"
  log "节点已安装，重启 ComfyUI 后生效"
}

need() { echo "$MODELS" | grep -qw "$1"; }

if need "h3"; then
  log "=== MiniMax H3 ==="
  download_repo "Comfy-Org/MiniMax-H3"
  link_weights "$CACHE_DIR/Comfy-Org_MiniMax-H3"
fi

if need "moss"; then
  log "=== MOSS-Image ==="
  download_repo "OpenMOSS-Team/MOSS-Image"
  link_weights "$CACHE_DIR/OpenMOSS-Team_MOSS-Image"
fi

if need "krea2"; then
  log "=== Krea2 (gated，需 HF_TOKEN 且已在网页接受协议) ==="
  [[ -n "${HF_TOKEN:-}" ]] || warn "未提供 HF_TOKEN；若 Krea2 仓库为 gated，下载会失败"
  download_repo "krea/Krea-2-Raw"
  link_weights "$CACHE_DIR/krea_Krea-2-Raw"
  download_repo "krea/Krea-2-Turbo"
  link_weights "$CACHE_DIR/krea_Krea-2-Turbo"
fi

install_nodes

log "=== 完成 ==="
log "模型: $MODELS"
log "缓存: $CACHE_DIR"
log "重启 ComfyUI 后在模型下拉框中应能看到权重文件"
log "注意: H3 原生节点需 ComfyUI >= 0.30，高级工作流需 >= 0.42"
