#include "appunti_riservati.h"

#include <flutter/standard_method_codec.h>

#include <cstring>
#include <string>

namespace {

// Un altro programma puo' tenere occupati gli appunti per un istante.
bool ApriAppunti(HWND finestra) {
  for (int tentativo = 0; tentativo < 5; ++tentativo) {
    if (::OpenClipboard(finestra)) {
      return true;
    }
    ::Sleep(20);
  }
  return false;
}

// Mette negli appunti, gia' aperti, |byte| byte nel formato |formato|.
bool Scrivi(UINT formato, const void* dati, size_t byte) {
  HGLOBAL memoria = ::GlobalAlloc(GMEM_MOVEABLE, byte);
  if (memoria == nullptr) {
    return false;
  }
  void* destinazione = ::GlobalLock(memoria);
  if (destinazione == nullptr) {
    ::GlobalFree(memoria);
    return false;
  }
  std::memcpy(destinazione, dati, byte);
  ::GlobalUnlock(memoria);
  if (::SetClipboardData(formato, memoria) == nullptr) {
    ::GlobalFree(memoria);
    return false;
  }
  return true;  // La memoria ora e' di Windows.
}

// Aggiunge il formato di Windows |nome| con valore zero.
bool Escludi(const wchar_t* nome) {
  const UINT formato = ::RegisterClipboardFormatW(nome);
  const DWORD zero = 0;
  return formato != 0 && Scrivi(formato, &zero, sizeof(zero));
}

std::wstring Utf16(const std::string& utf8) {
  const int lunghezza = static_cast<int>(utf8.size());
  const int caratteri = ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                              lunghezza, nullptr, 0);
  std::wstring utf16(caratteri, L'\0');
  if (caratteri > 0) {
    ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), lunghezza, &utf16[0],
                          caratteri);
  }
  return utf16;
}

bool Copia(HWND finestra, const std::wstring& testo) {
  if (!ApriAppunti(finestra)) {
    return false;
  }
  // Prima le esclusioni: se una non riesce, il testo non si scrive.
  const bool riuscita =
      ::EmptyClipboard() &&
      Escludi(L"ExcludeClipboardContentFromMonitorProcessing") &&
      Escludi(L"CanIncludeInClipboardHistory") &&
      Escludi(L"CanUploadToCloudClipboard") &&
      Scrivi(CF_UNICODETEXT, testo.c_str(),
             (testo.size() + 1) * sizeof(wchar_t));
  if (!riuscita) {
    ::EmptyClipboard();
  }
  ::CloseClipboard();
  return riuscita;
}

// Svuota senza scrivere un testo vuoto, che resterebbe nella cronologia.
bool Svuota(HWND finestra) {
  if (!ApriAppunti(finestra)) {
    return false;
  }
  const bool riuscita = ::EmptyClipboard() != 0;
  ::CloseClipboard();
  return riuscita;
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CreaCanaleAppunti(flutter::BinaryMessenger* messaggero, HWND finestra) {
  auto canale =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messaggero, "fratres_manager/appunti_riservati",
          &flutter::StandardMethodCodec::GetInstance());
  canale->SetMethodCallHandler(
      [finestra](
          const flutter::MethodCall<flutter::EncodableValue>& chiamata,
          std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
              esito) {
        bool riuscita = false;
        if (chiamata.method_name() == "copia") {
          const auto* testo = std::get_if<std::string>(chiamata.arguments());
          if (testo == nullptr) {
            esito->Error("argomento", "Manca il testo da copiare.");
            return;
          }
          riuscita = Copia(finestra, Utf16(*testo));
        } else if (chiamata.method_name() == "svuota") {
          riuscita = Svuota(finestra);
        } else {
          esito->NotImplemented();
          return;
        }
        if (riuscita) {
          esito->Success();
        } else {
          esito->Error("appunti", "Gli appunti non sono disponibili.");
        }
      });
  return canale;
}
