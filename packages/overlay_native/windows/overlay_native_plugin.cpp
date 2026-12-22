#include "overlay_native_plugin.h"

#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <audioclient.h>
#include <mmdeviceapi.h>
#include <shlobj.h>

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

namespace overlay_native {

namespace {

constexpr UINT WM_OVERLAY_UPDATE_TEXT = WM_APP + 1;
constexpr UINT WM_OVERLAY_UPDATE_STYLE = WM_APP + 2;
constexpr UINT WM_OVERLAY_CLOSE = WM_APP + 3;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return L"";
  std::wstring out(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                      static_cast<int>(utf8.size()), &out[0], len);
  return out;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return "";
  int len = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                                static_cast<int>(wide.size()), nullptr, 0,
                                nullptr, nullptr);
  if (len <= 0) return "";
  std::string out(static_cast<size_t>(len), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                      static_cast<int>(wide.size()), &out[0], len, nullptr,
                      nullptr);
  return out;
}

std::wstring GetModelsRootDir() {
  wchar_t path[MAX_PATH] = {0};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, path))) {
    std::wstring dir = std::wstring(path) + L"\\SubtitleOverlayPro\\models";
    CreateDirectoryW((std::wstring(path) + L"\\SubtitleOverlayPro").c_str(), nullptr);
    CreateDirectoryW(dir.c_str(), nullptr);
    return dir;
  }
  return L".\\models";
}

std::wstring GetDownloadsSubDir() {
  wchar_t* path = nullptr;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_Downloads, 0, nullptr, &path)) && path != nullptr) {
    std::wstring dir = std::wstring(path) + L"\\MovieTranslator";
    CoTaskMemFree(path);
    CreateDirectoryW(dir.c_str(), nullptr);
    return dir;
  }
  return L".";
}

std::wstring SanitizeFileName(const std::string& movie) {
  std::wstring w = Utf8ToWide(movie);
  const std::wstring bad = L"\\/:*?\"<>|";
  for (auto& ch : w) {
    if (bad.find(ch) != std::wstring::npos) ch = L' ';
  }
  while (!w.empty() && (w.front() == L' ' || w.front() == L'\t')) w.erase(w.begin());
  while (!w.empty() && (w.back() == L' ' || w.back() == L'\t')) w.pop_back();
  if (w.empty()) {
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                  std::chrono::system_clock::now().time_since_epoch())
                  .count();
    w = L"movie_" + std::to_wstring(ms);
  }
  return w;
}

int GetFreeSpaceMb(const std::wstring& dir) {
  ULARGE_INTEGER avail = {};
  if (GetDiskFreeSpaceExW(dir.c_str(), &avail, nullptr, nullptr)) {
    return static_cast<int>(avail.QuadPart / (1024ULL * 1024ULL));
  }
  return 0;
}

std::string FormatSrtTime(double sec) {
  if (sec < 0.0) sec = 0.0;
  long long ms = static_cast<long long>(sec * 1000.0);
  long long h = ms / 3600000;
  long long m = (ms / 60000) % 60;
  long long s = (ms / 1000) % 60;
  long long x = ms % 1000;
  char buf[32];
  std::snprintf(buf, sizeof(buf), "%02lld:%02lld:%02lld,%03lld", h, m, s, x);
  return std::string(buf);
}

COLORREF ArgbToColorRef(unsigned int argb) {
  BYTE r = static_cast<BYTE>((argb >> 16) & 0xFF);
  BYTE g = static_cast<BYTE>((argb >> 8) & 0xFF);
  BYTE b = static_cast<BYTE>(argb & 0xFF);
  return RGB(r, g, b);
}

struct OverlayState {
  std::mutex mtx;
  std::wstring text = L"";
  double font_size = 26.0;
  unsigned int text_color = 0xFFFFFFFF;
  unsigned int bg_color = 0xA6000000;
  double vertical_pos = 0.85;
  bool rtl = true;
};

OverlayState g_overlay_state;

void PositionOverlayWindow(HWND hwnd) {
  int sw = GetSystemMetrics(SM_CXSCREEN);
  int sh = GetSystemMetrics(SM_CYSCREEN);
  double vpos = 0.85;
  {
    std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
    vpos = std::max(0.02, std::min(0.95, g_overlay_state.vertical_pos));
  }
  int win_w = static_cast<int>(sw * 0.82);
  int win_h = 120;
  int x = (sw - win_w) / 2;
  int y = static_cast<int>(vpos * (sh - win_h - 40)) + 20;
  SetWindowPos(hwnd, HWND_TOPMOST, x, y, win_w, win_h,
               SWP_NOACTIVATE | SWP_SHOWWINDOW);
}

LRESULT CALLBACK OverlayWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
  switch (msg) {
    case WM_OVERLAY_UPDATE_TEXT:
      InvalidateRect(hwnd, nullptr, TRUE);
      return 0;
    case WM_OVERLAY_UPDATE_STYLE: {
      BYTE alpha = 180;
      {
        std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
        unsigned int a = (g_overlay_state.bg_color >> 24) & 0xFF;
        alpha = static_cast<BYTE>(std::max<unsigned int>(60, a));
      }
      SetLayeredWindowAttributes(hwnd, 0, alpha, LWA_ALPHA);
      PositionOverlayWindow(hwnd);
      InvalidateRect(hwnd, nullptr, TRUE);
      return 0;
    }
    case WM_OVERLAY_CLOSE:
      DestroyWindow(hwnd);
      return 0;
    case WM_PAINT: {
      PAINTSTRUCT ps;
      HDC hdc = BeginPaint(hwnd, &ps);
      RECT rc;
      GetClientRect(hwnd, &rc);

      std::wstring text;
      double font_size = 26.0;
      unsigned int text_color = 0xFFFFFFFF;
      unsigned int bg_color = 0xA6000000;
      bool rtl = true;
      {
        std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
        text = g_overlay_state.text;
        font_size = g_overlay_state.font_size;
        text_color = g_overlay_state.text_color;
        bg_color = g_overlay_state.bg_color;
        rtl = g_overlay_state.rtl;
      }

      HBRUSH bg_brush = CreateSolidBrush(ArgbToColorRef(bg_color));
      FillRect(hdc, &rc, bg_brush);
      DeleteObject(bg_brush);

      int font_px = -MulDiv(static_cast<int>(std::max(14.0, font_size)),
                            GetDeviceCaps(hdc, LOGPIXELSY), 72);
      HFONT font = CreateFontW(font_px, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE,
                               DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                               CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
                               DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
      HGDIOBJ old_font = SelectObject(hdc, font);
      SetBkMode(hdc, TRANSPARENT);
      SetTextColor(hdc, ArgbToColorRef(text_color));

      UINT flags = DT_CENTER | DT_VCENTER | DT_WORDBREAK | DT_NOPREFIX;
      if (rtl) flags |= DT_RTLREADING;
      RECT text_rc = rc;
      text_rc.left += 24;
      text_rc.right -= 24;
      DrawTextW(hdc, text.c_str(), -1, &text_rc, flags);

      SelectObject(hdc, old_font);
      DeleteObject(font);
      EndPaint(hwnd, &ps);
      return 0;
    }
    case WM_DESTROY:
      PostQuitMessage(0);
      return 0;
    default:
      return DefWindowProcW(hwnd, msg, wp, lp);
  }
}

std::string GetStringArg(const flutter::EncodableMap* args,
                         const char* key,
                         const std::string& def) {
  if (!args) return def;
  auto it = args->find(flutter::EncodableValue(key));
  if (it != args->end()) {
    if (const auto* s = std::get_if<std::string>(&it->second)) {
      return *s;
    }
  }
  return def;
}

}  // namespace

// static
void OverlayNativePlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "movie_translator/native",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<OverlayNativePlugin>();

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  registrar->AddPlugin(std::move(plugin));
}

OverlayNativePlugin::OverlayNativePlugin() = default;

OverlayNativePlugin::~OverlayNativePlugin() { StopPipeline(); }

void OverlayNativePlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto& method = method_call.method_name();
  const auto* args =
      std::get_if<flutter::EncodableMap>(method_call.arguments());

  if (method == "permissions") {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("supported")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("overlay")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("audio")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("isTv")] = flutter::EncodableValue(false);
    result->Success(flutter::EncodableValue(m));
    return;
  }

  if (method == "openOverlaySettings" || method == "requestAudio") {
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "modelStatus") {
    std::wstring dir = GetModelsRootDir();
    int free_mb = GetFreeSpaceMb(dir);
    flutter::EncodableMap m;
    m[flutter::EncodableValue("ready")] = flutter::EncodableValue(true);
    m[flutter::EncodableValue("sizeMb")] = flutter::EncodableValue(0.0);
    m[flutter::EncodableValue("freeMb")] = flutter::EncodableValue(free_mb);
    result->Success(flutter::EncodableValue(m));
    return;
  }

  if (method == "deleteModel") {
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "prepare") {
    progress_.store(100);
    {
      std::lock_guard<std::mutex> lock(state_mutex_);
      active_model_id_ = GetStringArg(args, "modelId", "fast_neural");
      progress_label_ = "جاهز لنظام Windows (WASAPI Loopback + Overlay)";
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "progress") {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("percent")] =
        flutter::EncodableValue(progress_.load());
    {
      std::lock_guard<std::mutex> lock(state_mutex_);
      m[flutter::EncodableValue("label")] =
          flutter::EncodableValue(progress_label_);
    }
    result->Success(flutter::EncodableValue(m));
    return;
  }

  if (method == "start") {
    std::string src = GetStringArg(args, "src", "en");
    std::string tgt = GetStringArg(args, "tgt", "ar");
    std::string movie = GetStringArg(args, "movie", "");
    {
      std::lock_guard<std::mutex> lock(state_mutex_);
      active_model_id_ = GetStringArg(args, "modelId", "fast_neural");
    }
    StartPipeline(src, tgt, movie);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "stop") {
    StopPipeline();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "status") {
    flutter::EncodableMap m;
    m[flutter::EncodableValue("running")] =
        flutter::EncodableValue(running_.load());
    m[flutter::EncodableValue("paused")] =
        flutter::EncodableValue(paused_.load());
    m[flutter::EncodableValue("silenceWarning")] =
        flutter::EncodableValue(silence_warning_.load());
    m[flutter::EncodableValue("isTv")] = flutter::EncodableValue(false);
    {
      std::lock_guard<std::mutex> lock(state_mutex_);
      m[flutter::EncodableValue("text")] = flutter::EncodableValue(last_text_);
      m[flutter::EncodableValue("error")] =
          flutter::EncodableValue(last_error_);
      m[flutter::EncodableValue("saved")] =
          flutter::EncodableValue(saved_path_);
    }
    result->Success(flutter::EncodableValue(m));
    return;
  }

  if (method == "style") {
    std::lock_guard<std::mutex> lock(state_mutex_);
    if (args) {
      auto read_double = [&](const char* key, double& target) {
        auto it = args->find(flutter::EncodableValue(key));
        if (it != args->end()) {
          if (const auto* d = std::get_if<double>(&it->second)) {
            target = *d;
          } else if (const auto* i = std::get_if<int32_t>(&it->second)) {
            target = static_cast<double>(*i);
          } else if (const auto* l = std::get_if<int64_t>(&it->second)) {
            target = static_cast<double>(*l);
          }
        }
      };
      auto read_uint = [&](const char* key, unsigned int& target) {
        auto it = args->find(flutter::EncodableValue(key));
        if (it != args->end()) {
          if (const auto* l = std::get_if<int64_t>(&it->second)) {
            target = static_cast<unsigned int>(*l);
          } else if (const auto* i = std::get_if<int32_t>(&it->second)) {
            target = static_cast<unsigned int>(*i);
          }
        }
      };
      auto read_bool = [&](const char* key, bool& target) {
        auto it = args->find(flutter::EncodableValue(key));
        if (it != args->end()) {
          if (const auto* b = std::get_if<bool>(&it->second)) {
            target = *b;
          }
        }
      };
      read_double("size", font_size_);
      read_uint("color", text_color_);
      read_uint("bg", bg_color_);
      read_double("pos", vertical_pos_);
      read_bool("bilingual", bilingual_);
      read_bool("rtl", rtl_);
    }
    UpdateOverlayStyle();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}

void OverlayNativePlugin::StartPipeline(const std::string& src,
                                        const std::string& tgt,
                                        const std::string& movie) {
  if (running_.load()) return;
  StopPipeline();

  stop_flag_.store(false);
  paused_.store(false);
  silence_warning_.store(false);
  running_.store(true);

  {
    std::lock_guard<std::mutex> lock(state_mutex_);
    last_error_.clear();
    srt_index_ = 0;
    std::wstring dir = GetDownloadsSubDir();
    std::wstring file_name = SanitizeFileName(movie) + L".srt";
    srt_path_ = dir + L"\\" + file_name;
    saved_path_ = WideToUtf8(srt_path_);
    last_text_ =
        "طبقة الترجمة العائمة نشطة على Windows (التقاط الصوت عبر WASAPI Loopback)";
    overlay_text_ = Utf8ToWide(last_text_);
  }

  overlay_thread_ = std::thread(&OverlayNativePlugin::OverlayThreadProc, this);
  audio_thread_ = std::thread(&OverlayNativePlugin::AudioThreadProc, this);
  (void)src;
  (void)tgt;
}

void OverlayNativePlugin::StopPipeline() {
  stop_flag_.store(true);
  running_.store(false);
  paused_.store(false);

  HWND hwnd = static_cast<HWND>(overlay_hwnd_);
  if (hwnd != nullptr && IsWindow(hwnd)) {
    PostMessageW(hwnd, WM_OVERLAY_CLOSE, 0, 0);
  }
  if (audio_thread_.joinable()) {
    audio_thread_.join();
  }
  if (overlay_thread_.joinable()) {
    overlay_thread_.join();
  }
  overlay_hwnd_ = nullptr;
}

void OverlayNativePlugin::UpdateOverlayText(const std::wstring& text) {
  {
    std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
    g_overlay_state.text = text;
  }
  HWND hwnd = static_cast<HWND>(overlay_hwnd_);
  if (hwnd != nullptr && IsWindow(hwnd)) {
    PostMessageW(hwnd, WM_OVERLAY_UPDATE_TEXT, 0, 0);
  }
}

void OverlayNativePlugin::UpdateOverlayStyle() {
  {
    std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
    g_overlay_state.font_size = font_size_;
    g_overlay_state.text_color = text_color_;
    g_overlay_state.bg_color = bg_color_;
    g_overlay_state.vertical_pos = vertical_pos_;
    g_overlay_state.rtl = rtl_;
  }
  HWND hwnd = static_cast<HWND>(overlay_hwnd_);
  if (hwnd != nullptr && IsWindow(hwnd)) {
    PostMessageW(hwnd, WM_OVERLAY_UPDATE_STYLE, 0, 0);
  }
}

void OverlayNativePlugin::OverlayThreadProc() {
  const wchar_t* kClassName = L"SubtitleOverlayProWindowClass";
  HINSTANCE hinst = GetModuleHandleW(nullptr);
  WNDCLASSEXW wc = {};
  wc.cbSize = sizeof(wc);
  wc.lpfnWndProc = OverlayWndProc;
  wc.hInstance = hinst;
  wc.lpszClassName = kClassName;
  RegisterClassExW(&wc);

  {
    std::lock_guard<std::mutex> lock(state_mutex_);
    std::lock_guard<std::mutex> olock(g_overlay_state.mtx);
    g_overlay_state.text = overlay_text_;
    g_overlay_state.font_size = font_size_;
    g_overlay_state.text_color = text_color_;
    g_overlay_state.bg_color = bg_color_;
    g_overlay_state.vertical_pos = vertical_pos_;
    g_overlay_state.rtl = rtl_;
  }

  HWND hwnd = CreateWindowExW(
      WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW |
          WS_EX_NOACTIVATE,
      kClassName, L"Subtitle Overlay Pro", WS_POPUP, 0, 0, 800, 120, nullptr,
      nullptr, hinst, nullptr);
  if (hwnd == nullptr) {
    running_.store(false);
    return;
  }

  overlay_hwnd_ = hwnd;
  BYTE alpha = 180;
  {
    std::lock_guard<std::mutex> lock(g_overlay_state.mtx);
    alpha = static_cast<BYTE>(
        std::max<unsigned int>(60, (g_overlay_state.bg_color >> 24) & 0xFF));
  }
  SetLayeredWindowAttributes(hwnd, 0, alpha, LWA_ALPHA);
  PositionOverlayWindow(hwnd);
  UpdateWindow(hwnd);

  MSG msg;
  while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
    TranslateMessage(&msg);
    DispatchMessageW(&msg);
  }
  overlay_hwnd_ = nullptr;
}

void OverlayNativePlugin::AudioThreadProc() {
  HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  bool co_init = SUCCEEDED(hr);

  IMMDeviceEnumerator* enumerator = nullptr;
  IMMDevice* device = nullptr;
  IAudioClient* audio_client = nullptr;
  IAudioCaptureClient* capture_client = nullptr;
  WAVEFORMATEX* mix_format = nullptr;

  auto cleanup = [&]() {
    if (audio_client) audio_client->Stop();
    if (mix_format) CoTaskMemFree(mix_format);
    if (capture_client) capture_client->Release();
    if (audio_client) audio_client->Release();
    if (device) device->Release();
    if (enumerator) enumerator->Release();
    if (co_init) CoUninitialize();
  };

  if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr,
                              CLSCTX_ALL, __uuidof(IMMDeviceEnumerator),
                              reinterpret_cast<void**>(&enumerator)))) {
    std::lock_guard<std::mutex> lock(state_mutex_);
    last_error_ = "تعذّر تهيئة خدمة الصوت على Windows";
    cleanup();
    return;
  }

  if (FAILED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)) ||
      FAILED(device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                              reinterpret_cast<void**>(&audio_client))) ||
      FAILED(audio_client->GetMixFormat(&mix_format))) {
    std::lock_guard<std::mutex> lock(state_mutex_);
    last_error_ = "تعذّر فتح مخرج الصوت الافتراضي لـ WASAPI Loopback";
    cleanup();
    return;
  }

  REFERENCE_TIME buffer_duration = 10000000;  // 1 second
  if (FAILED(audio_client->Initialize(
          AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK,
          buffer_duration, 0, mix_format, nullptr)) ||
      FAILED(audio_client->GetService(
          __uuidof(IAudioCaptureClient),
          reinterpret_cast<void**>(&capture_client))) ||
      FAILED(audio_client->Start())) {
    std::lock_guard<std::mutex> lock(state_mutex_);
    last_error_ = "فشل بدء التقاط صوت النظام (WASAPI Loopback)";
    cleanup();
    return;
  }

  int silent_ticks = 0;
  bool was_active = false;
  auto start_time = std::chrono::steady_clock::now();

  while (!stop_flag_.load()) {
    Sleep(100);
    UINT32 packet_length = 0;
    if (FAILED(capture_client->GetNextPacketSize(&packet_length))) {
      break;
    }

    double peak = 0.0;
    while (packet_length > 0 && !stop_flag_.load()) {
      BYTE* data = nullptr;
      UINT32 frames = 0;
      DWORD flags = 0;
      if (FAILED(capture_client->GetBuffer(&data, &frames, &flags, nullptr,
                                           nullptr))) {
        break;
      }
      if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && data != nullptr &&
          mix_format->wBitsPerSample == 32) {
        const float* samples = reinterpret_cast<const float*>(data);
        UINT32 count = frames * mix_format->nChannels;
        for (UINT32 i = 0; i < count; i += 4) {
          double v = std::fabs(static_cast<double>(samples[i]));
          if (v > peak) peak = v;
        }
      }
      capture_client->ReleaseBuffer(frames);
      if (FAILED(capture_client->GetNextPacketSize(&packet_length))) {
        break;
      }
    }

    if (peak > 0.01) {
      silent_ticks = 0;
      silence_warning_.store(false);
      if (!was_active) {
        was_active = true;
        std::string msg =
            "تم التقاط صوت النظام بنجاح — جاهز لربط محرك الترجمة (Vosk / Whisper)";
        {
          std::lock_guard<std::mutex> lock(state_mutex_);
          last_text_ = msg;
        }
        UpdateOverlayText(Utf8ToWide(msg));
        double elapsed = std::chrono::duration<double>(
                             std::chrono::steady_clock::now() - start_time)
                             .count();
        AppendSrtLine(msg, elapsed, elapsed + 2.5);
      }
    } else {
      silent_ticks++;
      if (silent_ticks >= 100 && !silence_warning_.load()) {
        silence_warning_.store(true);
        UpdateOverlayText(L"لا يوجد صوت حالياً من الجهاز — شغّل الفيلم لبدء الالتقاط");
      }
    }
  }

  cleanup();
}

void OverlayNativePlugin::AppendSrtLine(const std::string& text,
                                        double start_sec,
                                        double end_sec) {
  std::wstring path;
  int idx = 0;
  {
    std::lock_guard<std::mutex> lock(state_mutex_);
    if (srt_path_.empty()) return;
    path = srt_path_;
    srt_index_++;
    idx = srt_index_;
  }
  std::ofstream out(path.c_str(), std::ios::out | std::ios::app | std::ios::binary);
  if (!out.is_open()) return;
  out << idx << "\r\n"
      << FormatSrtTime(start_sec) << " --> " << FormatSrtTime(end_sec) << "\r\n"
      << text << "\r\n\r\n";
  out.flush();
}

}  // namespace overlay_native
