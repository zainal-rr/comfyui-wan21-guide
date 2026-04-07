#!/bin/bash
echo "Installing dependencies..."
pip install -q -r /workspace/ComfyUI/requirements.txt
pip install -q av torchsde einops aiohttp pydantic gguf accelerate opencv-python imageio-ffmpeg ftfy diffusers peft pyloudnorm comfy-aimdo comfy-kitchen
echo "Starting ComfyUI..."
cd /workspace/ComfyUI && python main.py --listen 0.0.0.0 --port 8188 --lowvram
