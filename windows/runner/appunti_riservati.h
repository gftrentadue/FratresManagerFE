#ifndef RUNNER_APPUNTI_RISERVATI_H_
#define RUNNER_APPUNTI_RISERVATI_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Il canale "fratres_manager/appunti_riservati" (DFE-74): copia un testo negli
// appunti escludendolo dalla cronologia (Win+V) e dagli appunti nel cloud, e
// svuota gli appunti. |finestra| diventa la proprietaria degli appunti.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CreaCanaleAppunti(flutter::BinaryMessenger* messaggero, HWND finestra);

#endif  // RUNNER_APPUNTI_RISERVATI_H_
