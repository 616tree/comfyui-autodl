#!/usr/bin/env bash
# AutoDL 实例内一键启动 ComfyUI（默认 6006，适配 AutoDL 自定义服务）
# 用法: bash start.sh
set -euo pipefail

COMFYUI_ROOT="${COMFYUI_ROOT:-/root/ComfyUI}"
PORT="${COMFYUI_PORT:-6006}"
LOG_FILE="${COMFYUI_LOG:-/root/comfyui.log}"
PID_FILE="${COMFYUI_PID_FILE:-/root/comfyui.pid}"
PY="${PYTHON_BIN:-python}"

log() { printf '[start] %s\n' "$*"; }
die() { printf '[start] ERROR: %s\n' "$*" >&2; exit 1; }

[[ -f "$COMFYUI_ROOT/main.py" ]] || die "未找到 $COMFYUI_ROOT/main.py，请先执行 setup.sh"
command -v "$PY" >/dev/null 2>&1 || die "python 未找到: $PY"

# 端口被占用时向后找空闲端口（最多 +10）
base_port="$PORT"
if command -v ss >/dev/null 2>&1; then
  while ss -ltn 2>/dev/null | grep -qE "[:.]${PORT}[[:space:]]"; do
    PORT=$((PORT + 1))
    if (( PORT > base_port + 10 )); then
      die "端口 ${base_port} 起连续 10 个端口均被占用"
    fi
  done
fi
[[ "$PORT" == "$base_port" ]] || log "端口 $base_port 被占用，改用 $PORT"

# 显存 < 40G 自动启用低显存模式
vram_mb=0
if command -v nvidia-smi >/dev/null 2>&1; then
  vram_mb="$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d ' ')"
  [[ "$vram_mb" =~ ^[0-9]+$ ]] || vram_mb=0
fi

args=(--listen 0.0.0.0 --port "$PORT" --disable-auto-launch)
if (( vram_mb > 0 && vram_mb < 40960 )); then
  log "显存 ${vram_mb}MB (<40G)，启用 --lowvram"
  args+=(--lowvram)
fi

log "启动: $PY main.py ${args[*]}"
cd "$COMFYUI_ROOT"
nohup "$PY" main.py "${args[@]}" > "$LOG_FILE" 2>&1 &
pid=$!
echo "$pid" > "$PID_FILE"

# 健康检查：最多等待 120s
for _ in $(seq 1 60); do
  if curl -fsS "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
    log "ComfyUI 就绪 -> http://127.0.0.1:${PORT} (PID $pid)"
    log "日志: $LOG_FILE"
    exit 0
  fi
  if ! kill -0 "$pid" 2>/dev/null; then
    tail -n 80 "$LOG_FILE" >&2
    die "进程提前退出"
  fi
  sleep 2
done

tail -n 80 "$LOG_FILE" >&2
die "启动超时（120s），请查看日志"
