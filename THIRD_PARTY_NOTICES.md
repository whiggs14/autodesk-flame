# Third-party notices

The Higgins Post plugins, engine, hooks and installers are Copyright (c) 2026 William Higgins (Higgins Post),
under the BSD 3-Clause License (see LICENSE). They are built with, or ship next to, the third-party work below,
each under its own licence. Where a kit carries third-party source code or model files, that folder also holds
the original licence file.

## 1. Inside the plugin binaries (every kit)

The plugins are OpenFX plugins built on the AIFX framework. Linked into the plugin binaries under the BSD 3-Clause License:

- **OpenFX** (headers and C++ Support library) - Copyright (c) 2025, OpenFX and contributors to the OpenFX project.
- **AIFX** (build framework and shared plugin code) - Copyright (c) 2026, the AIFX contributors.
- **tinyexr** (EXR reading and writing) - Copyright (c) 2014 - 2021, Syoyo Fujita and many contributors.
- **OpenEXR code inside tinyexr** (PIZ compression) - Copyright (c) 2002, Industrial Light & Magic, a division of Lucas
  Digital Ltd. LLC.

For each of the four notices above:

    Redistribution and use in source and binary forms, with or without
    modification, are permitted provided that the following conditions are met:

    1. Redistributions of source code must retain the above copyright notice, this
       list of conditions and the following disclaimer.

    2. Redistributions in binary form must reproduce the above copyright notice,
       this list of conditions and the following disclaimer in the documentation
       and/or other materials provided with the distribution.

    3. Neither the name of the copyright holder nor the names of its
       contributors may be used to endorse or promote products derived from
       this software without specific prior written permission.

    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
    AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
    IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
    DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
    FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
    DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
    SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
    CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
    OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
    OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

Also linked into the plugin binaries, under the MIT License:

- **nlohmann/json** (JSON for Modern C++) - Copyright (c) 2013-2022 Niels Lohmann.
- **miniz** (zip / deflate, used by tinyexr) - Copyright 2013-2014 RAD Game Tools and Valve Software;
  Copyright 2010-2014 Rich Geldreich and Tenacious Software LLC.

For each of the two notices above:

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in
    all copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
    THE SOFTWARE.

The AIFX build also lists OpenSSL, cpp-httplib, IXWebSocket and spdlog as dependencies; the native plugins do not use
them, and none of their code ends up in the published plugin binaries (checked on every Mac and Linux binary of the
1 Dec and 9 Dec 2026 kits).

## 2. Third-party source code carried in some kits

| Component | Licence | Kits |
|---|---|---|
| SEA-RAFT optical flow (Princeton Vision & Learning Lab), code and weights | BSD 3-Clause, Copyright (c) 2024 Princeton Vision & Learning Lab | Element, Face UV, Motion Vectors |
| WAFT optical flow (Princeton Vision & Learning Lab), code and weights | BSD 3-Clause, Copyright (c) 2025 Princeton Vision & Learning Lab | Motion Vectors |
| Depth Anything V2 (part of WAFT) | Apache-2.0 | Motion Vectors |
| BootsTAPIR / TAPNet in PyTorch, TAPNext++ (Google DeepMind) | Apache-2.0 | Element, Face UV, Body Tracking |
| Video Depth Anything | Apache-2.0 | Depth |
| SeedVR2 | Apache-2.0 | Upscale |
| RealDenseFace (Li et al.), code and weights | MIT, Copyright (c) 2026 Li Linzhou | Face UV |
| DINOv3 (Meta) - RealDenseFace's backbone is a fine-tune of it | DINOv3 License (DINOV3_LICENSE.md next to the code) | Face UV |
| OpenGL Mathematics (GLM), inside RealDenseFace | MIT (Happy Bunny licence alternative), Copyright (c) 2005 G-Truc Creation | Face UV |
| FLAME / MediaPipe correspondence from SMIRK | MIT | Face UV |

The BSD 3-Clause conditions and disclaimer in section 1 apply to SEA-RAFT and WAFT under their own copyright lines.

## 3. Model files carried in some kits

| Model | Licence | Kits |
|---|---|---|
| BlazeFace full range (Google MediaPipe), converted to ONNX | Apache-2.0 | Face UV |
| MediaPipe Face Landmarker mesh and BlazeFace (via uniface) | Apache-2.0 (uniface code: MIT) | Face UV |
| MediaPipe multi-class selfie segmenter, Copyright Google LLC | Apache-2.0 | Face UV |
| FLAME 2023 Open head model (Max Planck Institute for Intelligent Systems) | CC BY 4.0 - "FLAME: Learning a model of facial shape and expression from 4D scans", Li, Bolkart, Black, Li, Romero, SIGGRAPH Asia 2017 | Face UV |

## 4. Not in the kits: downloaded at install or first use

Models such as LTX-2.5 and its IC-LoRAs (Lightricks LTX-2 Community License), SAM 3 (Meta SAM licence),
Sapiens2 (Meta Sapiens2 licence), Depth Anything 3 and others are not part of these kits and are NOT covered by
the BSD licence above. The installers download them under their own licences - gated ones under your own
Hugging Face account after you accept their terms. Each node's section of the README lists its models and
licences. Python packages (PyTorch, ONNX Runtime, SciPy, trimesh, scikit-image, requests and others) are installed from
PyPI under their own licences.

Also downloaded at install, pinned and checked against a SHA-256, each under its own licence:
- DRUNet colour weights (Zhang et al., DPIR / KAIR release v1.0) for Denoise Native's Analyze Neural Pilot - MIT,
  Copyright (c) 2019 Kai Zhang; the licence file is put next to the weights.
- Brush v0.3.0 (Arthur Brussee) for Camera Track Native's Gaussian Splat training on the Mac - Apache-2.0; its
  LICENSE file comes with it.
