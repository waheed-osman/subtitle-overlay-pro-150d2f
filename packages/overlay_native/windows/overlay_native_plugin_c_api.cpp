#include "include/overlay_native/overlay_native_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "overlay_native_plugin.h"

void OverlayNativePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  overlay_native::OverlayNativePlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
