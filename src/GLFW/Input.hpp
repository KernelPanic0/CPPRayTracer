#pragma once
#include "../../includes/glad/glad.h"
#include "../../includes/imgui/imgui.h"
// #include "../Camera/Camera.hpp"
#include "../misc/Settings.hpp"
#include "../Engine/Raytracing/Renderer.hip.h"
#include <GLFW/glfw3.h> // System-installed GLFW
#include <algorithm>

namespace Input {
void MouseCallback(GLFWwindow *window, double xpos, double ypos);
void ProcessInput(GLFWwindow *window, bool &captureInput, CameraParams &camParams, bool &isRendering, std::unique_ptr<Renderer> &pRenderer);
extern float lastX, lastY;
extern bool mousePosDirty;
} // namespace Input
