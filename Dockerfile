# ComfyUI for AutoDL — PyTorch 2.8 / CUDA 12.8 / Python 3.12
# 构建后可在 AutoDL 保存为镜像，并在 autodl.art 发布时关联本仓库。
FROM pytorch/pytorch:2.8.0-cuda12.8-cudnn9-devel

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    COMFYUI_ROOT=/root/ComfyUI \
    AUTODL_DATA_DISK=/root/autodl-tmp

# ffmpeg: 视频节点; libgl1/libglib2.0-0: opencv 依赖
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        curl \
        wget \
        ffmpeg \
        libgl1 \
        libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

# ComfyUI 主程序（浅克隆，镜像体积可控）
RUN git clone --depth 1 https://github.com/Comfy-Org/ComfyUI.git ${COMFYUI_ROOT}

WORKDIR ${COMFYUI_ROOT}
RUN python -m pip install --upgrade pip \
    && python -m pip install -r requirements.txt

# 模型与输出放到数据盘，避免占用系统盘
RUN mkdir -p ${AUTODL_DATA_DISK}/ComfyUI/models \
             ${AUTODL_DATA_DISK}/ComfyUI/output \
             ${AUTODL_DATA_DISK}/ComfyUI/input

COPY config/extra_model_paths.yaml ${COMFYUI_ROOT}/extra_model_paths.yaml
COPY scripts/setup.sh /root/setup.sh
COPY scripts/start.sh /root/start.sh
RUN chmod +x /root/setup.sh /root/start.sh

WORKDIR /root
EXPOSE 6006
CMD ["bash", "/root/start.sh"]
