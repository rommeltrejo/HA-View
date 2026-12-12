#include "kiosk_channel.h"

#include <flutter/event_channel.h>
#include <flutter/event_sink.h>
#include <flutter/event_stream_handler.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <flutter/standard_message_codec.h>

#include <windows.h>
#include <physicalmonitorenumerationapi.h>
#include <highlevelmonitorconfigurationapi.h>
#include <wbemidl.h>
#include <comdef.h>

#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Devices.Enumeration.h>
#include <winrt/Windows.Devices.Sensors.h>
#include <winrt/base.h>

#include <cstdio>
#include <cstdint>
#include <memory>
#include <optional>
#include <string>

#include "watchdog.h"

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

// ---------------------------------------------------------------------------
// Brightness: WMI first (built-in panels), DDC/CI fallback
// (external monitors). Levels are percentages 0-100 here;
// Dart speaks 0.0-1.0.
// ---------------------------------------------------------------------------

class WmiBrightness {
 public:
  // Current brightness percent, or nullopt when WMI has no
  // monitor brightness (typical for external monitors).
  std::optional<int> Get() {
    IWbemClassObject* instance = QueryFirst(L"WmiMonitorBrightness");
    if (!instance) return std::nullopt;
    VARIANT value;
    VariantInit(&value);
    std::optional<int> result;
    if (SUCCEEDED(instance->Get(L"CurrentBrightness", 0, &value, nullptr,
                                nullptr)) &&
        value.vt == VT_UI1) {
      result = static_cast<int>(value.bVal);
    }
    VariantClear(&value);
    instance->Release();
    return result;
  }

  bool Set(int percent) {
    IWbemServices* services = Connect();
    if (!services) return false;
    bool ok = false;
    IWbemClassObject* instance = QueryFirst(L"WmiMonitorBrightnessMethods");
    if (instance) {
      VARIANT path;
      VariantInit(&path);
      if (SUCCEEDED(instance->Get(L"__RELPATH", 0, &path, nullptr, nullptr)) &&
          path.vt == VT_BSTR) {
        IWbemClassObject* class_obj = nullptr;
        if (SUCCEEDED(services->GetObject(
                _bstr_t(L"WmiMonitorBrightnessMethods"), 0, nullptr,
                &class_obj, nullptr))) {
          IWbemClassObject* in_params = nullptr;
          if (SUCCEEDED(class_obj->GetMethod(L"WmiSetBrightness", 0,
                                             &in_params, nullptr)) &&
              in_params) {
            VARIANT timeout;
            VariantInit(&timeout);
            timeout.vt = VT_I4;
            timeout.lVal = 0;
            in_params->Put(L"Timeout", 0, &timeout, 0);
            VARIANT brightness;
            VariantInit(&brightness);
            brightness.vt = VT_UI1;
            brightness.bVal = static_cast<BYTE>(percent);
            in_params->Put(L"Brightness", 0, &brightness, 0);
            IWbemClassObject* out_params = nullptr;
            ok = SUCCEEDED(services->ExecMethod(
                path.bstrVal, _bstr_t(L"WmiSetBrightness"), 0, nullptr,
                in_params, &out_params, nullptr));
            if (out_params) out_params->Release();
            in_params->Release();
          }
          class_obj->Release();
        }
      }
      VariantClear(&path);
      instance->Release();
    }
    services->Release();
    return ok;
  }

 private:
  IWbemServices* Connect() {
    IWbemLocator* locator = nullptr;
    if (FAILED(CoCreateInstance(CLSID_WbemLocator, nullptr,
                                CLSCTX_INPROC_SERVER, IID_IWbemLocator,
                                reinterpret_cast<void**>(&locator)))) {
      return nullptr;
    }
    IWbemServices* services = nullptr;
    HRESULT hr = locator->ConnectServer(
        _bstr_t(L"ROOT\\WMI"), nullptr, nullptr, nullptr, 0, nullptr,
        nullptr, &services);
    locator->Release();
    if (FAILED(hr)) return nullptr;
    CoSetProxyBlanket(services, RPC_C_AUTHN_WINNT, RPC_C_AUTHZ_NONE, nullptr,
                      RPC_C_AUTHN_LEVEL_CALL, RPC_C_IMP_LEVEL_IMPERSONATE,
                      nullptr, EOAC_NONE);
    return services;
  }

  IWbemClassObject* QueryFirst(const wchar_t* class_name) {
    IWbemServices* services = Connect();
    if (!services) return nullptr;
    std::wstring query = L"SELECT * FROM ";
    query += class_name;
    IEnumWbemClassObject* enumerator = nullptr;
    HRESULT hr = services->ExecQuery(
        _bstr_t(L"WQL"), _bstr_t(query.c_str()),
        WBEM_FLAG_FORWARD_ONLY | WBEM_FLAG_RETURN_IMMEDIATELY, nullptr,
        &enumerator);
    services->Release();
    if (FAILED(hr) || !enumerator) return nullptr;
    IWbemClassObject* instance = nullptr;
    ULONG returned = 0;
    hr = enumerator->Next(WBEM_INFINITE, 1, &instance, &returned);
    enumerator->Release();
    if (FAILED(hr) || returned == 0) return nullptr;
    return instance;
  }
};

// DDC/CI through the physical monitors of the primary
// display. Brightness is a 0-100 scale on most panels; the
// API reports min/current/max and we map percent onto it.
class DdcBrightness {
 public:
  std::optional<int> Get() {
    auto monitor = PrimaryPhysicalMonitor();
    if (!monitor) return std::nullopt;
    DWORD min = 0, current = 0, max = 0;
    std::optional<int> result;
    if (GetMonitorBrightness(*monitor, &min, &current, &max) && max > min) {
      result = static_cast<int>((current - min) * 100 / (max - min));
    }
    DestroyPhysicalMonitor(*monitor);
    return result;
  }

  bool Set(int percent) {
    auto monitor = PrimaryPhysicalMonitor();
    if (!monitor) return false;
    DWORD min = 0, current = 0, max = 0;
    bool ok = false;
    if (GetMonitorBrightness(*monitor, &min, &current, &max) && max > min) {
      DWORD target = min + (max - min) * static_cast<DWORD>(percent) / 100;
      ok = SetMonitorBrightness(*monitor, target) != FALSE;
    }
    DestroyPhysicalMonitor(*monitor);
    return ok;
  }

 private:
  std::optional<HANDLE> PrimaryPhysicalMonitor() {
    POINT origin{0, 0};
    HMONITOR monitor =
        MonitorFromPoint(origin, MONITOR_DEFAULTTOPRIMARY);
    DWORD count = 0;
    if (!GetNumberOfPhysicalMonitorsFromHMONITOR(monitor, &count) ||
        count == 0) {
      return std::nullopt;
    }
    auto physical = std::make_unique<PHYSICAL_MONITOR[]>(count);
    if (!GetPhysicalMonitorsFromHMONITOR(monitor, count, physical.get())) {
      return std::nullopt;
    }
    HANDLE handle = physical[0].hPhysicalMonitor;
    for (DWORD i = 1; i < count; ++i) {
      DestroyPhysicalMonitor(physical[i].hPhysicalMonitor);
    }
    return handle;
  }
};

std::optional<int> GetBrightnessPercent() {
  WmiBrightness wmi;
  if (auto value = wmi.Get()) return value;
  DdcBrightness ddc;
  return ddc.Get();
}

bool SetBrightnessPercent(int percent) {
  if (percent < 0) percent = 0;
  if (percent > 100) percent = 100;
  WmiBrightness wmi;
  if (wmi.Set(percent)) return true;
  DdcBrightness ddc;
  return ddc.Set(percent);
}

// Native-side saved level: captured on the first set after a
// restore, so restoreBrightness works even if Dart lost its
// saved value.
std::optional<int> g_saved_brightness;

// ---------------------------------------------------------------------------
// Proximity: WinRT ProximitySensor. ReadingChanged fires off
// the platform thread, so events hop through a message-only
// window whose WndProc (platform thread) feeds the sink.
// ---------------------------------------------------------------------------

constexpr UINT kProximityMessage = WM_APP + 0x4B;

// ProximitySensor has no GetDefault() (unlike the motion
// sensors): enumerate with its device selector and take
// the first match. Returns nullptr when no proximity
// sensor is present or enumeration fails.
winrt::Windows::Devices::Sensors::ProximitySensor GetProximitySensor() {
  using winrt::Windows::Devices::Enumeration::DeviceInformation;
  using winrt::Windows::Devices::Sensors::ProximitySensor;
  try {
    auto devices = DeviceInformation::FindAllAsync(
                       ProximitySensor::GetDeviceSelector())
                       .get();
    if (devices.Size() == 0) return nullptr;
    return ProximitySensor::FromId(devices.GetAt(0).Id());
  } catch (winrt::hresult_error const&) {
    return nullptr;
  }
}

class ProximityStreamHandler
    : public flutter::StreamHandler<EncodableValue> {
 protected:
  std::unique_ptr<flutter::StreamHandlerError<EncodableValue>>
  OnListenInternal(
      const EncodableValue* arguments,
      std::unique_ptr<flutter::EventSink<EncodableValue>>&& events) override {
    events_ = std::move(events);
    sensor_ = GetProximitySensor();
    if (!sensor_) {
      events_->Success(EncodableValue(false));
      return nullptr;
    }
    window_ = CreateMessageOnlyWindow();
    if (!window_) {
      events_->Success(EncodableValue(false));
      return nullptr;
    }
    token_ = sensor_.ReadingChanged(
        [this](auto&&, auto&& args) {
          bool isNear = args.Reading().IsDetected();
          PostMessage(window_, kProximityMessage, isNear ? 1 : 0, 0);
        });
    // Report the current reading right away.
    auto reading = sensor_.GetCurrentReading();
    events_->Success(EncodableValue(reading && reading.IsDetected()));
    return nullptr;
  }

  std::unique_ptr<flutter::StreamHandlerError<EncodableValue>>
  OnCancelInternal(const EncodableValue* arguments) override {
    if (sensor_ && token_.value != 0) {
      sensor_.ReadingChanged(token_);
    }
    token_ = {};
    sensor_ = nullptr;
    if (window_) {
      DestroyWindow(window_);
      window_ = nullptr;
    }
    events_.reset();
    return nullptr;
  }

 private:
  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) {
    if (message == kProximityMessage) {
      auto* self = reinterpret_cast<ProximityStreamHandler*>(
          GetWindowLongPtr(window, GWLP_USERDATA));
      if (self && self->events_) {
        self->events_->Success(EncodableValue(wparam != 0));
      }
      return 0;
    }
    return DefWindowProc(window, message, wparam, lparam);
  }

  HWND CreateMessageOnlyWindow() {
    static const wchar_t* kClassName = L"HaViewProximitySink";
    static bool registered = false;
    HINSTANCE instance = GetModuleHandle(nullptr);
    if (!registered) {
      WNDCLASSEX wc{};
      wc.cbSize = sizeof(wc);
      wc.lpfnWndProc = WndProc;
      wc.hInstance = instance;
      wc.lpszClassName = kClassName;
      if (!RegisterClassEx(&wc)) return nullptr;
      registered = true;
    }
    HWND window = CreateWindowEx(0, kClassName, L"", 0, 0, 0, 0, 0,
                                 HWND_MESSAGE, nullptr, instance, nullptr);
    if (window) {
      SetWindowLongPtr(window, GWLP_USERDATA,
                       reinterpret_cast<LONG_PTR>(this));
    }
    return window;
  }

  std::unique_ptr<flutter::EventSink<EncodableValue>> events_;
  winrt::Windows::Devices::Sensors::ProximitySensor sensor_{nullptr};
  winrt::event_token token_{};
  HWND window_ = nullptr;
};

}  // namespace

void RegisterKioskChannels(flutter::BinaryMessenger* messenger) {
  auto method_channel =
      std::make_shared<flutter::MethodChannel<EncodableValue>>(
          messenger, "ha_view/kiosk",
          &flutter::StandardMethodCodec::GetInstance());
  method_channel->SetMethodCallHandler(
      [](const flutter::MethodCall<EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        const std::string& method = call.method_name();
        if (method == "getBrightness") {
          auto percent = GetBrightnessPercent();
          if (percent) {
            result->Success(EncodableValue(*percent / 100.0));
          } else {
            result->Success();
          }
        } else if (method == "setBrightness") {
          double level = 1.0;
          if (auto* args = std::get_if<EncodableMap>(call.arguments())) {
            auto it = args->find(EncodableValue("level"));
            if (it != args->end()) {
              if (auto* v = std::get_if<double>(&it->second)) level = *v;
            }
          }
          if (!g_saved_brightness) {
            g_saved_brightness = GetBrightnessPercent();
          }
          result->Success(EncodableValue(
              SetBrightnessPercent(static_cast<int>(level * 100))));
        } else if (method == "restoreBrightness") {
          bool ok = false;
          if (g_saved_brightness) {
            ok = SetBrightnessPercent(*g_saved_brightness);
            g_saved_brightness.reset();
          }
          result->Success(EncodableValue(ok));
        } else if (method == "heartbeat") {
          // Refresh the heartbeat file the watchdog reads
          // (see watchdog.h). Content is the write time in
          // epoch milliseconds; the watchdog judges by the
          // file's modification time.
          std::wstring dir = HaViewDataDir();
          CreateDirectoryW(dir.c_str(), nullptr);
          FILE* file = nullptr;
          if (_wfopen_s(&file, HaViewHeartbeatPath().c_str(), L"w") == 0 &&
              file) {
            FILETIME now;
            GetSystemTimeAsFileTime(&now);
            ULARGE_INTEGER ticks;
            ticks.LowPart = now.dwLowDateTime;
            ticks.HighPart = now.dwHighDateTime;
            long long millis =
                static_cast<long long>(ticks.QuadPart / 10000ULL) -
                11644473600000LL;
            fprintf(file, "%lld\n", millis);
            fclose(file);
            result->Success(EncodableValue(true));
          } else {
            result->Success(EncodableValue(false));
          }
        } else if (method == "proximityAvailable") {
          result->Success(EncodableValue(GetProximitySensor() != nullptr));
        } else {
          result->NotImplemented();
        }
      });

  auto event_channel =
      std::make_shared<flutter::EventChannel<EncodableValue>>(
          messenger, "ha_view/proximity",
          &flutter::StandardMethodCodec::GetInstance());
  event_channel->SetStreamHandler(
      std::make_unique<ProximityStreamHandler>());

  // Keep the channels alive for the process lifetime.
  static auto keep_alive = std::make_pair(method_channel, event_channel);
  (void)keep_alive;
}
