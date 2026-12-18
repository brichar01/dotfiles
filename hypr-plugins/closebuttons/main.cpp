#include <cmath>
#include <map>
#include <linux/input-event-codes.h>

#include <cairo/cairo.h>

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/state/ViewState.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/WindowRenderPresentation.hpp>
#include <hyprland/src/render/decorations/IHyprWindowDecoration.hpp>
#include <hyprland/src/render/pass/TexPassElement.hpp>

// ------------------------------------------------------- Constants --------------------------------------------------------

constexpr double BUTTON_SIZE   = 18.0;
constexpr double BUTTON_MARGIN = 6.0;
constexpr double CROSS_INSET   = 0.3;
constexpr double CROSS_WIDTH   = 0.12;

// Nord aurora red with Nord snow storm white.
constexpr double FILL_RGBA[4]  = {0.749, 0.380, 0.416, 0.9};
constexpr double CROSS_RGBA[4] = {0.925, 0.937, 0.957, 1.0};

// --------------------------------------------------------- State ----------------------------------------------------------

inline HANDLE                    g_handle = nullptr;
inline bool                      g_visible = false;
inline uint32_t                  g_swallowedButton = 0;
inline CHyprSignalListener       g_openListener;
inline CHyprSignalListener       g_buttonListener;
inline std::map<int, SP<Render::ITexture>> g_textures;

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

// -------------------------------------------------------- Drawing ---------------------------------------------------------

/// Return the button box for a window, in global logical coordinates.
static CBox buttonBox(PHLWINDOW window) {
    const CBox surface = window->getWindowMainSurfaceBox();
    return {surface.x + surface.w - BUTTON_MARGIN - BUTTON_SIZE, surface.y + BUTTON_MARGIN, BUTTON_SIZE, BUTTON_SIZE};
}

/// Return a cached texture of the button, drawn at a square pixel size.
static SP<Render::ITexture> buttonTexture(int pixels) {
    if (const auto found = g_textures.find(pixels); found != g_textures.end())
        return found->second;

    const auto surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, pixels, pixels);
    const auto cairo   = cairo_create(surface);
    const double size  = pixels;

    cairo_set_antialias(cairo, CAIRO_ANTIALIAS_BEST);
    cairo_set_source_rgba(cairo, FILL_RGBA[0], FILL_RGBA[1], FILL_RGBA[2], FILL_RGBA[3]);
    cairo_arc(cairo, size / 2.0, size / 2.0, size / 2.0, 0, 2 * M_PI);
    cairo_fill(cairo);

    cairo_set_source_rgba(cairo, CROSS_RGBA[0], CROSS_RGBA[1], CROSS_RGBA[2], CROSS_RGBA[3]);
    cairo_set_line_width(cairo, size * CROSS_WIDTH);
    cairo_set_line_cap(cairo, CAIRO_LINE_CAP_ROUND);
    cairo_move_to(cairo, size * CROSS_INSET, size * CROSS_INSET);
    cairo_line_to(cairo, size * (1 - CROSS_INSET), size * (1 - CROSS_INSET));
    cairo_move_to(cairo, size * (1 - CROSS_INSET), size * CROSS_INSET);
    cairo_line_to(cairo, size * CROSS_INSET, size * (1 - CROSS_INSET));
    cairo_stroke(cairo);

    cairo_surface_flush(surface);
    auto texture = g_pHyprRenderer->createTexture(surface);
    cairo_destroy(cairo);
    cairo_surface_destroy(surface);

    g_textures[pixels] = texture;
    return texture;
}

class CCloseButtonDecoration : public IHyprWindowDecoration {
  public:
    CCloseButtonDecoration(PHLWINDOW window) : IHyprWindowDecoration(window), m_window(window) {}

    SDecorationPositioningInfo getPositioningInfo() override {
        return {};
    }

    void onPositioningReply(const SDecorationPositioningReply&) override {}

    void draw(Render::CRenderContext& ctx, PHLMONITOR monitor, float const& a, const Render::SWindowRenderPresentation& presentation) override {
        const auto window = m_window.lock();
        if (!g_visible || !window)
            return;

        CBox box = buttonBox(window)
                       .translate(presentation.workspaceOffset + presentation.floatingOffset - monitor->m_position)
                       .scale(monitor->m_scale)
                       .round();
        if (box.w < 1)
            return;

        CTexPassElement::SRenderData data;
        data.tex = buttonTexture(sc<int>(box.w));
        data.box = box;
        data.a   = a;
        g_pHyprRenderer->addPassElement(ctx, makeUnique<CTexPassElement>(std::move(data)));
    }

    eDecorationType getDecorationType() override {
        return DECORATION_CUSTOM;
    }

    void updateWindow(PHLWINDOW) override {}

    void damageEntire() override {
        if (const auto window = m_window.lock())
            g_pHyprRenderer->damageBox(buttonBox(window).expand(2));
    }

    eDecorationLayer getDecorationLayer() override {
        return DECORATION_LAYER_OVERLAY;
    }

    uint64_t getDecorationFlags() override {
        return DECORATION_NON_SOLID;
    }

    std::string getDisplayName() override {
        return "CloseButton";
    }

  private:
    PHLWINDOWREF m_window;
};

// --------------------------------------------------------- Input ----------------------------------------------------------

/// Return the window whose close button is under the cursor, if any.
static PHLWINDOW windowUnderButton() {
    if (!g_visible || g_pInputManager->m_lastFocusOnLS || g_pSessionLockManager->isSessionLocked())
        return nullptr;

    const auto cursor = g_pInputManager->getMouseCoordsInternal();
    const auto window = Desktop::viewState()->hitTest().windowAt(cursor, Desktop::View::ALLOW_FLOATING | Desktop::View::RESERVED_EXTENTS | Desktop::View::INPUT_EXTENTS);
    if (!window || window->hasPopupAt(cursor) || !buttonBox(window).containsPoint(cursor))
        return nullptr;

    return window;
}

static void onMouseButton(IPointer::SButtonEvent event, Event::SCallbackInfo& info) {
    if (event.state == WL_POINTER_BUTTON_STATE_RELEASED) {
        // The client never saw the press, so it must not see the release.
        if (event.button == g_swallowedButton) {
            g_swallowedButton = 0;
            info.cancelled    = true;
        }
        return;
    }

    if (event.button != BTN_LEFT)
        return;

    const auto window = windowUnderButton();
    if (!window)
        return;

    info.cancelled    = true;
    g_swallowedButton = event.button;
    if (window->m_closeableSince <= Time::steadyNow())
        window->sendClose();
}

// ------------------------------------------------------- Lifecycle --------------------------------------------------------

static void decorate(PHLWINDOW window) {
    HyprlandAPI::addWindowDecoration(g_handle, window, makeShared<CCloseButtonDecoration>(window));
}

static void damageAllButtons() {
    for (const auto& window : Desktop::windowState()->windows()) {
        if (window->mapped())
            g_pHyprRenderer->damageBox(buttonBox(window).expand(2));
    }
}

static int luaToggle(lua_State*) {
    g_visible = !g_visible;
    damageAllButtons();
    return 0;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_handle = handle;

    if (__hyprland_api_get_hash() != std::string{__hyprland_api_get_client_hash()}) {
        HyprlandAPI::addNotification(handle, "[closebuttons] Built against other Hyprland headers, not loading", CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);
        throw std::runtime_error("[closebuttons] version mismatch");
    }

    g_openListener   = Event::bus()->m_events.window.open.listen([](PHLWINDOW window) { decorate(window); });
    g_buttonListener = Event::bus()->m_events.input.mouse.button.listen(onMouseButton);

    for (const auto& window : Desktop::windowState()->windows()) {
        if (window->mapped())
            decorate(window);
    }

    if (!HyprlandAPI::addLuaFunction(handle, "closebuttons", "toggle", luaToggle))
        HyprlandAPI::addNotification(handle, "[closebuttons] Could not register hl.plugin.closebuttons.toggle", CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);

    return {"closebuttons", "Draws a close button on each window, toggled with hl.plugin.closebuttons.toggle()", "benri", "0.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_openListener.reset();
    g_buttonListener.reset();
    damageAllButtons();
    g_textures.clear();
}
