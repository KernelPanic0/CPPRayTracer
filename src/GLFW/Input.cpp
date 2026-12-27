#include "Input.hpp"
#include <iostream>
#include <memory>

namespace Input {
float lastX, lastY = 400.0f;
void MouseCallback(GLFWwindow *window, double xpos, double ypos) {
  ImGuiIO &io = ImGui::GetIO();
  if (io.WantCaptureKeyboard)
    return;

  float xoffset = xpos - lastX;
  float yoffset = lastY - ypos; // reversed since z-coordinates range from bottom to top
  lastX = xpos;
  lastY = ypos;

  // Camera *camera = static_cast<Camera *>(glfwGetWindowUserPointer(window));
  // camera->MoveCamera(xoffset, yoffset);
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