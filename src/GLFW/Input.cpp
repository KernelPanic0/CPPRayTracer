#include "Input.hpp"
#include <iostream>
#include <memory>

namespace Input {
float lastX, lastY = 400.0f;
float yaw = 0.0f, pitch = 1.0f;
float sensitivity = 0.002f;
bool mousePosDirty = false;
void MouseCallback(GLFWwindow *window, double xpos, double ypos) {
  float xOffset = xpos - lastX;
  float yOffset = lastY - ypos;

  yaw += xOffset * sensitivity;
  pitch = std::clamp(pitch + yOffset * sensitivity, -1.55f, 1.55f);
  lastX = xpos;
  lastY = ypos;

  mousePosDirty = true;
}

void ProcessInput(GLFWwindow *window, bool &captureInput, CameraParams &camParams, bool &isRendering, std::unique_ptr<Renderer> &pRenderer) {
  glfwPollEvents();

  if (glfwGetKey(window, GLFW_KEY_ESCAPE) == GLFW_PRESS)
    captureInput = false;

  if (!captureInput) {
    ImGui::GetIO().MouseDrawCursor = false;
    ImGuiIO &io = ImGui::GetIO();
    (void)io;
    io.ConfigFlags |= ImGuiConfigFlags_NoMouseCursorChange; // Enable Keyboard Controls
    glfwSetInputMode(window, GLFW_CURSOR, GLFW_CURSOR_NORMAL);
    return;
  } else {
    if (mousePosDirty) {
        pRenderer->camParams.lookDirection = Vector3(cosf(pitch) * sinf(yaw), sinf(pitch), -cosf(pitch) * cosf(yaw));
        pRenderer->ClearAccumulation();
        mousePosDirty = false;
    }

    glfwSetInputMode(window, GLFW_CURSOR, GLFW_CURSOR_DISABLED);
  }

  // Movement
  float cameraSpeed = 5.05f * Settings::deltaTime;
  if (glfwGetKey(window, GLFW_KEY_LEFT_SHIFT) == GLFW_PRESS) {
    cameraSpeed = 15.05f * Settings::deltaTime;
  }

  if (glfwGetKey(window, GLFW_KEY_W) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * pRenderer->camParams.lookDirection;
      pRenderer->camParams.center += moveAmount;
      pRenderer->ClearAccumulation();
  }
  if (glfwGetKey(window, GLFW_KEY_S) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * pRenderer->camParams.lookDirection;
      pRenderer->camParams.center -= moveAmount;
      pRenderer->ClearAccumulation();
  }
  if (glfwGetKey(window, GLFW_KEY_A) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * Vector3::Cross(pRenderer->camParams.lookDirection, pRenderer->camParams.upDirection);
      pRenderer->camParams.center -= moveAmount;
      pRenderer->ClearAccumulation();
  }
  if (glfwGetKey(window, GLFW_KEY_D) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * Vector3::Cross(pRenderer->camParams.lookDirection, pRenderer->camParams.upDirection);
      pRenderer->camParams.center += moveAmount;
      pRenderer->ClearAccumulation();
  }

  if (glfwGetKey(window, GLFW_KEY_E) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * pRenderer->camParams.upDirection;
      pRenderer->camParams.center += moveAmount;
      pRenderer->ClearAccumulation();
  }
  if (glfwGetKey(window, GLFW_KEY_Q) == GLFW_PRESS) {
      Vector3 moveAmount = cameraSpeed * -pRenderer->camParams.upDirection;
      pRenderer->camParams.center += moveAmount;
      pRenderer->ClearAccumulation();
  }
}
} // namespace Input