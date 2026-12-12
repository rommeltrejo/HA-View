#ifndef RUNNER_KIOSK_CHANNEL_H_
#define RUNNER_KIOSK_CHANNEL_H_

#include <flutter/binary_messenger.h>

// Registers the kiosk platform channels Dart talks to (see
// lib/services/kiosk_platform.dart): hardware brightness via
// WMI (built-in panels) with DDC/CI fallback (external
// monitors), and the WinRT proximity sensor as a near/far
// event stream. Every duty reports unavailable cleanly on
// hardware without it.
void RegisterKioskChannels(flutter::BinaryMessenger* messenger);

#endif  // RUNNER_KIOSK_CHANNEL_H_
