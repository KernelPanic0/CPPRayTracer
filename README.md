# C++ Ray Tracer
A C++20/HIP physically based Ray Tracer (technically, path tracer).

## Screenshots
<img src='./img/output.png' width='600'/>
<img src='./img/output2.png' width='600'/>
<img src='./img/ui.png' width='600'/>

## Current Features
* Multiple different material types
    * Diffuse
    * Metallic
    * Glass
    * Sheen
* Diffuse Lights
* ImGUI Interactive User Interface
* Variable resolution, ray bounce count, samples per pixel
* Intrinsic anti-aliasing 
* Bucketed rendering
* Progressive rendering
* Saving results to png
* Custom OBJ Parser (very basic, still needs work)
* Rendering of primitive shapes like Spheres and Triangles (via Möller–Trumbore intersection algorithm)
* Model Loading

## Todo
* Complete Disney Principled BSDF
* NEE & MIS
* Build a BVH algorithm to accelerate rendering times

## Requirements
You can build the project for both AMD or NVIDIA hardware.

The required libraries are as follows:
### AMD
* AMD GPU supported by ROCm, and AMD-compatible graphics drivers
* hipcc
* hiprand
* OpenGL/GLFW/X11 development libraries

### NVIDIA
* proprietary NVIDIA drivers
* nvcc
* libcudart
* libcuda
* HIP toolkit/compiler capable of compiling with HIP_PLATFORM=nvidia
* hipcc
* OpenGL/GLFW/X11 development libraries
Note the nvidia architecture is also hardcoded in the make file! You may have to change this for your specific graphics card.

## Build
This has only been tested and developed on Linux. To build for windows you may have to reconfigure the makefile.

```bash
make BACKEND=nvidia # choose either amd or nvidia
```

For a release-style build:

```bash
make DEBUG=0 all
```

## Run

```bash
make run
```

The executable is written to `build/raytracer`.