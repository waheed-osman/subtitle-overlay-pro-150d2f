#ifndef FLUTTER_PLUGIN_OVERLAY_NATIVE_PLUGIN_H_
#define FLUTTER_PLUGIN_OVERLAY_NATIVE_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <atomic>
#include <memory>
#include <mutex>
#include <string>
#include <thread>

namespace overlay_native {

class OverlayNativePlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  OverlayNativePlugin();
  ~OverlayNativePlugin() override;

  OverlayNativePlugin(const OverlayNativePlugin&) = delete;
  OverlayNativePlugin& operator=(const OverlayNativePlugin&) = delete;

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void StartPipeline(const std::string& src,
                     const std::string& tgt,
                     const std::string& movie);
  void StopPipeline();
  void OverlayThreadProc();
  void AudioThreadProc();
  void UpdateOverlayText(const std::wstring& text);
  void UpdateOverlayStyle();
  void AppendSrtLine(const std::string& text, double start_sec, double end_sec);

  std::mutex state_mutex_;
  std::atomic<bool> running_{false};
  std::atomic<bool> paused_{false};
  std::atomic<bool> stop_flag_{false};
  std::atomic<bool> silence_warning_{false};
  std::atomic<int> progress_{0};

  // إعدادات مظهر الترجمة العائمة
  double font_size_ = 26.0;
  unsigned int text_color_ = 0xFFFFFFFF;
  unsigned int bg_color_ = 0xA6000000;
  double vertical_pos_ = 0.85;
  bool bilingual_ = true;
  bool rtl_ = true;

  std::string progress_label_;
  std::string last_text_;
  std::string last_error_;
  std::string saved_path_;
  std::string active_model_id_ = "fast_neural";
  std::wstring overlay_text_;
  std::wstring srt_path_;
  int srt_index_ = 0;

  void* overlay_hwnd_ = nullptr;
  std::thread overlay_thread_;
  std::thread audio_thread_;
};

}  // namespace overlay_native

#endif  // FLUTTER_PLUGIN_OVERLAY_NATIVE_PLUGIN_H_
