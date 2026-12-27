#include "UI.hpp"
#define IM_MAX(A, B) (((A) >= (B)) ? (A) : (B))

UI::UI(std::shared_ptr<Window> &pWindow) : pWindow(pWindow) {
    // Camera *camera = static_cast<Camera *>(glfwGetWindowUserPointer(window->window));
    // this->camera = camera;

    IMGUI_CHECKVERSION();
    ImGui::CreateContext();

    ImGuiIO &io = ImGui::GetIO();
    (void)io;
    io.ConfigFlags |= ImGuiConfigFlags_NavEnableKeyboard; // Enable Keyboard Controls
    io.ConfigFlags |= ImGuiConfigFlags_DockingEnable;     // Enable Keyboard Controls

    ImGui_ImplGlfw_InitForOpenGL(pWindow->window, true);
    ImGui_ImplOpenGL3_Init("#version 330");
    ImGui::StyleColorsDark();
}

void UI::Render(ImTextureID texture, std::unique_ptr<Renderer> &pRenderer, WorldData &pWorld) {
    ImGui_ImplOpenGL3_NewFrame();
    ImGui_ImplGlfw_NewFrame();
    // ImGui::SetNextWindowViewport(viewport->ID);

    ImGui::NewFrame();
    if (Settings::uiVisible) {
        const ImGuiViewport *viewport = ImGui::GetMainViewport();
        ImGui::SetNextWindowPos(viewport->WorkPos);
        ImGui::SetNextWindowSize(viewport->WorkSize);

        // Set window flags for fullscreen UI
        ImGuiWindowFlags flags = ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoSavedSettings | ImGuiWindowFlags_NoBringToFrontOnFocus;

        ImGui::Begin("##fullscreen", nullptr, flags);

        ImGui::BeginChild("Viewport", ImVec2(ImGui::GetContentRegionAvail().x - 230, 0), true);
        ImGui::Text("Viewport");
        int tex_w = 400;
        int tex_h = 400;
        ImageViewer::DrawOptions();
        ImVec2 canvas_size = ImGui::GetContentRegionAvail();
        ImVec2 canvas_min_size = ImGui::IsWindowAppearing() ? ImVec2(3.0f * tex_w, 4.0f * tex_h) : ImVec2(1.0f, 1.0f);
        canvas_size = ImVec2(IM_MAX(canvas_size.x, canvas_min_size.x), IM_MAX(canvas_size.y, canvas_min_size.y));

        ImageViewer::DrawCanvas(canvas_size, texture, pRenderer->camParams.imageWidth, pRenderer->camParams.imageHeight);
        ImGui::EndChild();

        ImGui::SameLine();

        // Right: Controls
        ImGui::BeginChild("Controls", ImVec2(220, 0), true);

        ImGui::Text("Rendering...");
        ImGui::Separator();

        ImGui::Text("Progress");
        ImGui::ProgressBar(*pRenderer->progress); // float 0.0 - 1.0
        // std::cout << *pRenderer->progress << "\n";

        ImGui::Separator();
        ImGui::Text("Settings");

        if (pRenderer->isRendering) {
            ImGui::PushItemFlag(ImGuiItemFlags_Disabled, true);
            ImGui::PushStyleVar(ImGuiStyleVar_Alpha, ImGui::GetStyle().Alpha * 0.5f);
        }

        static const char *items[]{"Progressive", "Bucket"};
        static int selectedItem = 0;
        if (ImGui::Combo("Rendering method", &selectedItem, items, IM_ARRAYSIZE(items))) {
            // Here event is fired
        }

        if (ImGui::DragInt("Image Width", &pRenderer->camParams.imageWidth, 1)) {
            pRenderer->camParams.imageHeight = pRenderer->camParams.imageWidth / (pRenderer->camParams.aspectRatio);
            pRenderer->Resize(pRenderer->camParams.imageWidth, pRenderer->camParams.imageHeight);
        }

        ImGui::SliderInt("Samples", &pRenderer->camParams.samplesPerPixel, 1, 1000);
        ImGui::SliderInt("Max Depth", &pRenderer->camParams.maxDepth, 1, 200);

        if (pRenderer->isRendering) {
            ImGui::PopItemFlag();
            ImGui::PopStyleVar();
        }

        ImGui::Separator();
        ImGui::Checkbox("Interactive", &pRenderer->captureInput);

        if (pRenderer->captureInput) {
            ImGui::TextColored(ImVec4(0.4, 0.4, 0.4, 1.0), "Press ESC to free the mouse");
        }

        ImGui::Separator();
        ImGui::Text("Stats");
        ImGui::Text("Resolution: %dx%d", pRenderer->camParams.imageWidth, (int)pRenderer->camParams.imageHeight);
        ImGui::Text("Rays cast: %d", pRenderer->renderStats->raysCast);
        ImGui::Text("Aspect Ratio: %d:%d", (int)pRenderer->camParams.aspectNum, (int)pRenderer->camParams.aspectDenom);

        ImGui::Separator();

        if (ImGui::Button(!pRenderer->isRendering ? "Start Render" : "Stop Render", ImVec2(-1, 0))) {
            if (workerThread.joinable()) {
                workerThread.request_stop();
                workerThread.detach();
            }

            if (pRenderer->isRendering) {
                pRenderer->RequestStop();
            } else {
                workerThread = std::jthread([&pRenderer, &pWorld](std::stop_token st) {
                    pRenderer->UpdateWorld(pWorld);
                    if (selectedItem == 0) { // progressive accumulation
                        pRenderer->RenderAccumulation();
                    } else { // bucket
                        pRenderer->RenderFrame();
                    }
                });
            }
        }

        if (pRenderer->isRendering || *pRenderer->progress == 1.0f) {
            ImGui::PushItemFlag(ImGuiItemFlags_Disabled, true);
            ImGui::PushStyleVar(ImGuiStyleVar_Alpha, ImGui::GetStyle().Alpha * 0.5f);
        }

        if (ImGui::Button("Save Image", ImVec2(-1, 0))) {
            stbi_write_png("output.png", pRenderer->camParams.imageWidth, pRenderer->camParams.imageHeight, 3, pRenderer->hOutputBuffer, pRenderer->camParams.imageWidth * 3 * sizeof(uint8_t));
        }

        if (pRenderer->isRendering || *pRenderer->progress == 1.0f) {
            ImGui::PopItemFlag();
            ImGui::PopStyleVar();
        }
        // if (ImGui::Button("Stop Render", ImVec2(-1, 0))) {

        //   // StopRender();
        // }

        ImGui::EndChild();
        // ImGui::ShowDemoWindow(&Settings::uiVisible);
    }

    ImGui::End();

    // ImGui rendering
    ImGui::Render();
    ImGui_ImplOpenGL3_RenderDrawData(ImGui::GetDrawData());
}