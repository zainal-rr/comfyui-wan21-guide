# ComfyUI Wan 2.1 Image to Video Generation

A personal project exploring AI video generation using the Wan 2.1 14B model running on cloud GPU infrastructure via RunPod.

This repository contains the workflow configuration, startup script, and documentation for replicating the setup.

---

## What This Project Does

Takes a single reference image and generates a short animated video using the Wan 2.1 image to video AI model. The model animates the subject in the image based on a text prompt describing the desired motion.

Example use case: input a photo of a person → output a 5 second video of that person dancing.

---

## Infrastructure

| Component | Details |
|---|---|
| Cloud Provider | RunPod |
| GPU | NVIDIA A100 SXM4 80GB |
| GPU VRAM | 80 GB |
| Container Disk | 30 GB |
| Volume Disk | 50 GB |
| Exposed Ports | 8188 (ComfyUI) and 8888 (Jupyter) |
| Approximate Cost | USD 1.50 to 2.50 per hour |

The A100 SXM4 with 80GB VRAM is recommended because the Wan 2.1 14B model requires approximately 40GB VRAM when loaded with its text encoder. Smaller GPUs like the RTX 4090 (24GB) can run it but require additional memory management techniques (block swapping).

---

## AI Models Used

All models are from Hugging Face under the Comfy-Org Wan 2.1 repackaged collection.

| Model | File | Size | Purpose |
|---|---|---|---|
| Diffusion model | wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors | 16 GB | Core video generation model |
| Text encoder | umt5_xxl_fp16.safetensors | 11 GB | Converts text prompts to model embeddings |
| VAE | wan_2.1_vae.safetensors | 243 MB | Encodes and decodes video frames |
| CLIP Vision | clip_vision_h.safetensors | 1.2 GB | Encodes the reference image |

---

## Software Stack

| Software | Purpose |
|---|---|
| ComfyUI 0.18.1 | Node based AI workflow interface |
| ComfyUI WanVideoWrapper | Custom nodes for Wan 2.1 model support |
| ComfyUI VideoHelperSuite | Video output and format conversion nodes |
| Python 3.11 | Runtime environment |
| PyTorch 2.4.1 + CUDA 12.4 | GPU acceleration |

---

## Repository Contents

| File | Description |
|---|---|
| README.md | This documentation file |
| i2v_wan21_workflow.json | Complete ComfyUI workflow ready to import |
| start_comfyui.sh | Startup script for RunPod pod |

---

## How to Replicate This Setup

### Step 1: Create a RunPod Account

Go to runpod.io and create an account. Add a minimum of USD 10 in credits via the Billing section.

### Step 2: Add Your SSH Key

Before deploying a pod, add your SSH public key to your RunPod account.

On your Mac or Linux machine:

```
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ""
cat ~/.ssh/id_ed25519.pub
```

Copy the output. Go to RunPod Settings then SSH Public Keys, paste the key and save.

### Step 3: Deploy a Pod

In the RunPod console, click Deploy and configure:

- GPU: A100 SXM4 80GB (recommended) or RTX 4090 (requires extra config)
- Container disk: 30 GB
- Volume disk: 50 GB
- Expose HTTP Ports: 8188 and 8888
- Enable SSH terminal: Yes

Deploy the pod and wait for it to reach Running status.

### Step 4: Connect to Your Pod

Access your pod through:

- ComfyUI interface: `https://[your-pod-id]-8188.proxy.runpod.net`
- Jupyter file browser: `https://[your-pod-id]-8888.proxy.runpod.net`
- SSH: shown in the RunPod console under Connect

### Step 5: Install ComfyUI and Dependencies

Open the web terminal in RunPod and run:

```
pip install sqlalchemy alembic tqdm gguf accelerate opencv-python imageio-ffmpeg ftfy diffusers peft protobuf pyloudnorm av torchsde einops aiohttp pydantic comfy-aimdo comfy-kitchen scipy
```

Then clone ComfyUI:

```
cd /workspace
git clone https://github.com/comfyanonymous/ComfyUI.git
cd ComfyUI
pip install -r requirements.txt
```

Install the custom nodes:

```
cd /workspace/ComfyUI/custom_nodes
git clone https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git
git clone https://github.com/kijai/ComfyUI-WanVideoWrapper.git
pip install -r ComfyUI-WanVideoWrapper/requirements.txt
```

### Step 6: Upload the Startup Script

Upload `start_comfyui.sh` from this repository to `/workspace/` on your pod using the Jupyter file browser.

Every time the pod restarts, run:

```
bash /workspace/start_comfyui.sh
```

This reinstalls all Python dependencies (which are lost on container restart) and starts ComfyUI automatically.

### Step 7: Download the AI Models

Run the following in the web terminal. All models download to the persistent volume and survive pod restarts.

```
cd /workspace/ComfyUI/models
mkdir -p diffusion_models text_encoders vae clip_vision loras
```

Download all four models (can run simultaneously):

```
wget -O diffusion_models/wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/diffusion_models/wan2.1_i2v_480p_14B_fp8_e4m3fn.safetensors"

wget -O text_encoders/umt5_xxl_fp16.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5_xxl_fp16.safetensors"

wget -O vae/wan_2.1_vae.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors"

wget -O clip_vision/clip_vision_h.safetensors "https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/clip_vision/clip_vision_h.safetensors"
```

### Step 8: Import the Workflow

1. Open ComfyUI at `https://[your-pod-id]-8188.proxy.runpod.net`
2. Upload `i2v_wan21_workflow.json` from this repository to `/workspace/ComfyUI/user/default/workflows/` via Jupyter
3. In ComfyUI click the menu icon, go to Workflows, and select `i2v_wan21`

### Step 9: Generate Your First Video

1. Upload your reference image in the Load Image node
2. Fill in your positive and negative prompts in the WanVideoTextEncode node
3. Click Queue
4. Wait approximately 5 to 8 minutes for the A100 to finish
5. Download the output video from the ComfyUI output panel or via Jupyter at `workspace/ComfyUI/output/`

---

## Workflow Node Architecture

The workflow uses the following node chain:

```
WanVideoLoraSelect (optional)
         |
         v lora (optional)
WanVideoModelLoader
         |
         v WANVIDEOMODEL
         |
         +----------------------------> WanVideoSampler <----+----+
                                               |              |    |
LoadWanVideoT5TextEncoder                      |              |    |
         |                                     |              |    |
         v                                     |              |    |
WanVideoTextEncode --------------------------> text_embeds    |    |
                                                              |    |
CLIPVisionLoader                                              |    |
         |                                                    |    |
         v                                                    |    |
WanVideoClipVisionEncode <-- LoadImage                        |    |
         |                                                    |    |
         v clip_embeds                                        |    |
WanVideoImageToVideoEncode <-- LoadImage (start_image)        |    |
         |      ^                                             |    |
         |      | vae                                         |    |
         v      |                                             |    |
WanVideoVAELoader -----------------------------------------> image_embeds
                                                              |
                                               WanVideoSampler
                                                      |
                                                      v
                                               WanVideoDecode <-- WanVideoVAELoader
                                                      |
                                                      v
                                               VHS_VideoCombine (saves MP4)
```

---

## Generation Settings

| Setting | Value | Notes |
|---|---|---|
| Steps | 40 | Higher than default for better quality |
| CFG | 6.0 | Guidance scale |
| Shift | 8.0 | Noise schedule shift for 480p |
| Scheduler | unipc | Most stable option for Wan 2.1 |
| noise aug strength | 0.07 | Sweet spot for natural motion |
| Resolution | 832 x 480 | Native resolution for this model |
| Frames | 81 | 5 seconds at 16fps |
| Output format | MP4 H264 | Universal playback |
| Output FPS | 16 | Standard for Wan 2.1 |

### Notes on noise_aug_strength

This parameter controls how much the model can deviate from the source image to generate motion:

- 0.0: Video is very stiff, minimal motion
- 0.05 to 0.10: Good balance, natural looking motion (recommended)
- 0.2 and above: Dynamic motion but causes distortion and identity loss

---

## Optional LoRA Support

LoRA (Low Rank Adaptation) files can be added to customize the motion style or appearance. Upload LoRA files to `/workspace/ComfyUI/models/loras/` via Jupyter.

Important notes:
- LoRA must be trained specifically for Wan 2.1 to work correctly
- LTX Video LoRAs and SDXL LoRAs are not compatible
- The `WanVideoLoraSelect` node connects to the optional `lora` input on `WanVideoModelLoader`
- Always set `merge_loras = false` when using fp8 quantized models

---

## Troubleshooting

| Error | Cause | Fix |
|---|---|---|
| safetensors incomplete metadata | Corrupted model file | Delete and re-download using wget directly |
| Out of Memory | Not enough VRAM | Use A100 80GB or enable block swap for 24GB GPUs |
| merge_loras ValueError | Merge enabled with fp8 model | Set merge_loras = false in LoRA select node |
| White screen or 502 on port 8188 | ComfyUI still starting | Wait 30 seconds and refresh the browser |
| Dependencies missing after restart | Container layer reset | Run bash /workspace/start_comfyui.sh |
| Workflow nodes appear empty | Browser cache | Press Ctrl Shift R then reload the workflow |
| LoRA has no visible effect | Incompatible LoRA architecture | Confirm LoRA is trained for Wan 2.1 |

---

## Cost Management

RunPod charges by the hour while the pod is running, even when idle.

- Stop the pod via the RunPod console after each session
- A100 SXM4 costs approximately USD 1.50 to 2.50 per hour
- A 5 second video takes approximately 5 to 8 minutes to generate
- All models and outputs are saved on the volume disk and persist between sessions

---

## References

- ComfyUI: https://github.com/comfyanonymous/ComfyUI
- ComfyUI WanVideoWrapper: https://github.com/kijai/ComfyUI-WanVideoWrapper
- ComfyUI VideoHelperSuite: https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite
- Wan 2.1 models on Hugging Face: https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged
- RunPod: https://runpod.io
