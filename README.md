# ComfyUI Wan 2.1 Image to Video Generation Guide

## Complete Replication Guide
**Author:** Brian (OpenClaw AI Assistant)  
**Date:** 7 April 2026  
**Purpose:** Full step by step guide to replicate the ComfyUI Wan 2.1 i2v setup on RunPod

---

## Overview

This guide documents how to set up ComfyUI with the Wan 2.1 14B image to video model on a RunPod cloud GPU. By the end of this guide, you will be able to generate 5 second videos from a single image using AI, with optional LoRA support for custom styles and motion.

**What you will need:**
- A RunPod account (runpod.io)
- At least USD 10 in RunPod credits
- A source image to animate
- Basic familiarity with web browsers

---

## Part 1: RunPod Account and Pod Setup

### Step 1: Create RunPod Account

1. Go to https://runpod.io
2. Sign up with your email
3. Go to Billing and add a minimum of USD 10 in credits

### Step 2: Deploy a GPU Pod

1. Go to https://www.runpod.io/console/pods
2. Click **Deploy** (the plus button)
3. Select **A100 SXM4 80GB** as your GPU
   - This has 80GB VRAM which is sufficient for the 14B model with no memory tricks needed
   - Cost is approximately USD 1.50 to 2.50 per hour
   - RTX 4090 (24GB) can work but requires memory optimizations
4. Click **Customize Deployment**
5. Set the following:
   - Container disk: **30 GB**
   - Volume disk: **50 GB**
   - Expose HTTP Ports: **8188, 8888**
   - Enable SSH: **Yes**
6. Click **Deploy**

### Step 3: Add SSH Key (Required for Remote Access)

Before deploying, add your SSH public key to RunPod:

1. On your Mac, open Terminal and run:
   ```
   ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ""
   cat ~/.ssh/id_ed25519.pub
   ```
2. Copy the output
3. Go to RunPod Settings → SSH Public Keys
4. Paste your key and save
5. **Stop and restart your pod** for the key to take effect

### Step 4: Access Your Pod

Once the pod is running, find your connection details in the RunPod console:
- ComfyUI browser: `https://[your-pod-id]-8188.proxy.runpod.net`
- Jupyter browser: `https://[your-pod-id]-8888.proxy.runpod.net`
- SSH: `ssh root@[IP] -p [PORT] -i ~/.ssh/id_ed25519`

---

## Part 2: Installing ComfyUI and Dependencies

### Step 1: Open the Web Terminal

In the RunPod console, click **Connect** then **Web Terminal**.

### Step 2: Install All Dependencies

Run this single command (it installs everything at once):

```
pip install sqlalchemy alembic tqdm gguf accelerate opencv-python imageio-ffmpeg ftfy diffusers peft protobuf pyloudnorm av torchsde einops aiohttp pydantic comfy-aimdo comfy-kitchen scipy
```

### Step 3: Clone and Set Up ComfyUI

```
cd /workspace
git clone https://github.com/comfyanonymous/ComfyUI.git
cd ComfyUI
pip install -r requirements.txt
```

### Step 4: Install Custom Nodes

```
cd /workspace/ComfyUI/custom_nodes
git clone https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git
git clone https://github.com/kijai/ComfyUI-WanVideoWrapper.git
pip install -r ComfyUI-WanVideoWrapper/requirements.txt
```

### Step 5: Create the Startup Script

This script ensures all dependencies are reinstalled if the container resets. Save it to the persistent volume so it survives restarts:

Create a file at `/workspace/start_comfyui.sh` with this content:

```
#!/bin/bash
echo "Installing dependencies..."
pip install -q -r /workspace/ComfyUI/requirements.txt
pip install -q av torchsde einops aiohttp pydantic gguf accelerate opencv-python imageio-ffmpeg ftfy diffusers peft pyloudnorm comfy-aimdo comfy-kitchen scipy
echo "Starting ComfyUI..."
cd /workspace/ComfyUI && python main.py --listen 0.0.0.0 --port 8188
```

Every time you restart the pod, just run:
```
bash /workspace/start_comfyui.sh
```

---

## Part 3: Downloading the AI Models

All models must be downloaded to the persistent volume (`/workspace`). Run these commands in the web terminal:

```
cd /workspace/ComfyUI/models
mkdir -p diffusion_models text_encoders vae clip_vision loras
```

### Download the Main Diffusion Model (16GB)

```
wget -O diffusion_models/wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/diffusion_models/wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors"
```

### Download the Text Encoder (11GB)

```
wget -O text_encoders/umt5_xxl_fp16.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp16.safetensors"
```

### Download the VAE (243MB)

```
wget -O vae/wan_2.1_vae.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors"
```

### Download CLIP Vision (1.2GB)

```
wget -O clip_vision/clip_vision_h.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/clip_vision/clip_vision_h.safetensors"
```

**Tip:** You can run all four downloads simultaneously by adding `&` after each wget command and `wait` at the end.

---

## Part 4: Starting ComfyUI

Once models are downloaded, start ComfyUI:

```
cd /workspace/ComfyUI
python main.py --listen 0.0.0.0 --port 8188
```

Then open your browser and go to:
`https://[your-pod-id]-8188.proxy.runpod.net`

You should see the ComfyUI interface.

---

## Part 5: The Workflow

### Node Structure

The complete i2v workflow connects nodes in this order:

```
WanVideoLoraSelect (optional)
        ↓ lora
WanVideoModelLoader ──────────────────────────────────────────→ WanVideoSampler
                                                                        ↑
LoadWanVideoT5TextEncoder → WanVideoTextEncode ──────────────→ text_embeds
                                                                        ↑
CLIPVisionLoader → WanVideoClipVisionEncode → WanVideoImageToVideoEncode → image_embeds
                           ↑                          ↑
LoadImage ─────────────────┘──────────────────────────┘
                                                       ↑
WanVideoVAELoader ─────────────────────────────────────┘──────→ WanVideoDecode → VHS_VideoCombine
```

### Installing the Workflow

1. Create the folder: `/workspace/ComfyUI/user/default/workflows/`
2. Upload the `i2v_wan21.json` file via Jupyter file browser
3. In ComfyUI, click the menu icon → Workflows → i2v_wan21

### Key Node Settings

**WanVideoModelLoader:**
- Model: `wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors`
- Base precision: `bf16`
- Quantization: `disabled`
- Load device: `main_device` (for 80GB GPU) or `offload_device` (for 24GB GPU)

**LoadWanVideoT5TextEncoder:**
- Model: `umt5_xxl_fp16.safetensors`
- Precision: `bf16`

**WanVideoTextEncode:**
- Positive prompt: your text describing the scene and motion
- Negative prompt: things to avoid
- Device: `gpu` (for 80GB) or `cpu` (for 24GB)

**WanVideoImageToVideoEncode:**
- Width: 832
- Height: 480
- Frames: 81 (5 seconds at 16fps) or 160 (10 seconds)
- noise_aug_strength: 0.07 (sweet spot for motion without distortion)

**WanVideoSampler:**
- Steps: 40
- CFG: 6.0
- Shift: 8.0
- Seed: any number (change for different results)
- Scheduler: `unipc`

**VHS_VideoCombine:**
- Frame rate: 16
- Format: `video/h264-mp4`
- Filename prefix: `wan_i2v`

---

## Part 6: Prompt Engineering for Best Results

### Prompt Formula

```
[Subject description] + [Dance style] + [Motion description] + [Camera instruction] + [Quality terms]
```

### Example Positive Prompt for Dancing

```
A beautiful young woman with long dark hair wearing a tight black mini dress and black stockings dancing gracefully, fluid hip-hop dance moves, swaying hips, arms moving rhythmically, hair flowing, confident smile, slim figure, slender body, sharp facial features, static shot, fixed camera, tripod shot, modern interior background, cinematic lighting, photorealistic, high quality, 4K, smooth natural motion
```

### Example Negative Prompt

```
cartoon, anime, illustration, blurry, low quality, deformed, distorted, bad anatomy, extra limbs, mutated, flickering, jittery, choppy motion, morphing, melting, warping, camera movement, panning, zooming, watermark
```

### Important Tips

1. **Always add "static shot, fixed camera, tripod shot"** to prevent the AI from moving the camera instead of the character
2. **Be specific about dance style** (fluid hip-hop, ballet, contemporary) not just "dancing"
3. **Match the prompt to what is visible in the image** — do not describe body parts not visible in the frame
4. **For the source image:** Use full body shots with clean backgrounds for best results. Avoid selfies with outstretched arms.

---

## Part 7: Adding LoRA Models

### What is a LoRA?

LoRA (Low Rank Adaptation) is a small file that modifies the AI model's behavior to add specific styles or motion patterns. For example, a dancing LoRA can make the character move in a specific dance style.

### LoRA Compatibility Requirements

Your LoRA must be trained specifically for **Wan 2.1**. Incompatible LoRAs:
- LTX LoRAs: will not work at all (different architecture)
- SDXL LoRAs: will not work (different architecture)  
- Wan 2.2 LoRAs: may partially work but results are unpredictable

### Uploading a LoRA

1. Open Jupyter at `https://[pod-id]-8888.proxy.runpod.net`
2. Navigate to `workspace → ComfyUI → models → loras`
3. Click the upload button and upload your `.safetensors` LoRA file
4. Wait for the upload to complete fully before using it

**Important:** Always verify the upload is complete. An incomplete upload causes a safetensors corruption error.

### LoRA Node Connection

The `WanVideoLoraSelect` node connects to the optional `lora` input on `WanVideoModelLoader`. This is the correct and official way.

**Critical setting:** Always set `merge_loras = false` when using fp8 models. The fp8 model does not support LoRA merging.

### Adding Multiple LoRAs

To chain multiple LoRAs:
1. Add a second `WanVideoLoraSelect` node
2. Connect the first LoRA's output to the second LoRA's `prev_lora` input
3. The final LoRA connects to the model loader

---

## Part 8: Troubleshooting Common Errors

### Error: safetensors incomplete metadata

**Cause:** A model file was corrupted during download or upload.  
**Fix:** Delete the file and re-download. Use `wget` directly instead of uploading via Jupyter for large files.

### Error: Out of Memory (OOM)

**Cause:** Not enough VRAM on GPU.  
**Fix on 24GB GPU:**
- Add `WanVideoBlockSwap` node with 40 blocks connected to model loader
- Set load device to `offload_device`
- Set text encoding device to `cpu`
- Run ComfyUI with `--lowvram` flag

**Fix:** Upgrade to A100 80GB which eliminates all OOM issues.

### Error: merge_loras ValueError

**Cause:** LoRA merge is enabled but fp8 model does not support it.  
**Fix:** Set `merge_loras = false` in `WanVideoLoraSelect` node.

### Error: Port white screen or 502

**Cause:** ComfyUI is still loading or crashed.  
**Fix:** Wait 30 seconds and refresh. If still broken, check the web terminal for errors.

### Dependencies Lost After Restart

**Cause:** Container reset loses pip installs.  
**Fix:** Run `bash /workspace/start_comfyui.sh` after every pod restart.

---

## Part 9: Downloading Your Generated Video

After generation completes, the video appears in the ComfyUI output panel on the right side. Click it to download directly to your computer.

Alternatively, access the file via Jupyter at:
`workspace → ComfyUI → output → wan_i2v_XXXXX.mp4`

---

## Part 10: Cost Management

- **Stop your pod when not in use** — you are charged per hour even when idle
- A100 SXM4 costs approximately USD 1.50 to 2.50 per hour
- A 5 second video generation takes approximately 5 to 8 minutes
- Always stop the pod via RunPod console after your session

---

## Quick Reference Card

| Item | Value |
|---|---|
| GPU Recommended | A100 SXM4 80GB |
| Main Model Size | 16GB |
| Text Encoder Size | 11GB |
| Total Disk Needed | 50GB volume |
| Steps | 40 |
| CFG | 6.0 |
| Shift | 8.0 |
| Scheduler | unipc |
| noise aug | 0.07 |
| Resolution | 832 x 480 |
| Frames for 5s | 81 |
| Frames for 10s | 160 |
| Output format | MP4 H264 |
| Output FPS | 16 |
