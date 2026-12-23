// What Windows calls in this library: to make the text service, and to register it.
#include <msctf.h>
#include <olectl.h>
#include <strsafe.h>

#include <new>

#include "Globals.h"
#include "TextService.h"

HINSTANCE module = nullptr;
LONG objects = 0;

namespace {

constexpr WCHAR kName[] = L"Lynk – Tiếng Việt";
constexpr WCHAR kClassKey[] = L"Software\\Classes\\CLSID\\{EBB686E6-1601-4278-AF89-DF31DE88DBA2}";

// The US keys in the Vietnamese language. The Vietnamese layout of Windows has ă, â and ê on the
// digits, which are keys of VNI, and passwords are typed without Lynk Key.
const HKL kKeyboardLayout = reinterpret_cast<HKL>(static_cast<ULONG_PTR>(0x0409042A));

class Factory final : public IClassFactory {
public:
    STDMETHODIMP QueryInterface(REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, IID_IClassFactory))
            return E_NOINTERFACE;
        *object = static_cast<IClassFactory*>(this);
        AddRef();
        return S_OK;
    }
    // One for the life of the library.
    STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&objects); }
    STDMETHODIMP_(ULONG) Release() override { return InterlockedDecrement(&objects); }

    STDMETHODIMP CreateInstance(IUnknown* outer, REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (outer) return CLASS_E_NOAGGREGATION;
        auto* service = new (std::nothrow) TextService();
        if (!service) return E_OUTOFMEMORY;
        const HRESULT result = service->QueryInterface(id, object);
        service->Release();
        return result;
    }
    STDMETHODIMP LockServer(BOOL isLocked) override {
        if (isLocked)
            InterlockedIncrement(&objects);
        else
            InterlockedDecrement(&objects);
        return S_OK;
    }
};

Factory factory;

bool setValue(HKEY key, const WCHAR* name, const WCHAR* value) {
    const DWORD size = static_cast<DWORD>((lstrlenW(value) + 1) * sizeof(WCHAR));
    return RegSetValueExW(key, name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value), size) ==
           ERROR_SUCCESS;
}

bool registerClass(const WCHAR* path) {
    HKEY key = nullptr, server = nullptr;
    if (RegCreateKeyExW(
            HKEY_LOCAL_MACHINE, kClassKey, 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr) !=
        ERROR_SUCCESS)
        return false;
    bool isDone = setValue(key, nullptr, kName) &&
                  RegCreateKeyExW(
                      key, L"InprocServer32", 0, nullptr, 0, KEY_WRITE, nullptr, &server,
                      nullptr) == ERROR_SUCCESS;
    if (isDone)
        isDone = setValue(server, nullptr, path) &&
                 setValue(server, L"ThreadingModel", L"Apartment");
    if (server) RegCloseKey(server);
    RegCloseKey(key);
    return isDone;
}

// The keyboard kind, and where it works: apps from the Store, the desktop's search, elevated
// prompts.
const GUID kCategories[] = {
    GUID_TFCAT_TIP_KEYBOARD, GUID_TFCAT_DISPLAYATTRIBUTEPROVIDER,
    GUID_TFCAT_TIPCAP_IMMERSIVESUPPORT, GUID_TFCAT_TIPCAP_SYSTRAYSUPPORT,
    GUID_TFCAT_TIPCAP_UIELEMENTENABLED, GUID_TFCAT_TIPCAP_COMLESS};

HRESULT registerService(const WCHAR* path) {
    ITfInputProcessorProfileMgr* profiles = nullptr;
    HRESULT result = CoCreateInstance(
        CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
        IID_ITfInputProcessorProfileMgr, reinterpret_cast<void**>(&profiles));
    if (FAILED(result)) return result;
    result = profiles->RegisterProfile(
        kTextServiceClass, kLanguage, kProfile, kName, lstrlenW(kName), path, lstrlenW(path), 0,
        kKeyboardLayout, 0, TRUE, 0);
    profiles->Release();
    if (FAILED(result)) return result;

    ITfCategoryMgr* categories = nullptr;
    result = CoCreateInstance(
        CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr,
        reinterpret_cast<void**>(&categories));
    if (FAILED(result)) return result;
    for (const GUID& category : kCategories) {
        result = categories->RegisterCategory(kTextServiceClass, category, kTextServiceClass);
        if (FAILED(result)) break;
    }
    categories->Release();
    return result;
}

void unregisterService() {
    ITfCategoryMgr* categories = nullptr;
    if (SUCCEEDED(CoCreateInstance(
            CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr,
            reinterpret_cast<void**>(&categories)))) {
        for (const GUID& category : kCategories)
            categories->UnregisterCategory(kTextServiceClass, category, kTextServiceClass);
        categories->Release();
    }
    ITfInputProcessorProfileMgr* profiles = nullptr;
    if (SUCCEEDED(CoCreateInstance(
            CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
            IID_ITfInputProcessorProfileMgr, reinterpret_cast<void**>(&profiles)))) {
        profiles->UnregisterProfile(kTextServiceClass, kLanguage, kProfile, 0);
        profiles->Release();
    }
}

}  // namespace

bool pathBesideModule(const WCHAR* name, WCHAR (&path)[MAX_PATH]) {
    const DWORD length = GetModuleFileNameW(module, path, MAX_PATH);
    if (length == 0 || length >= MAX_PATH) return false;
    WCHAR* slash = wcsrchr(path, L'\\');
    if (!slash) return false;
    slash[1] = 0;
    return SUCCEEDED(StringCchCatW(path, MAX_PATH, name));
}

UINT32 writtenOptions() {
    DWORD value = 0, size = sizeof value;
    const LSTATUS result = RegGetValueW(
        HKEY_CURRENT_USER, L"Software\\Lynk Key", L"TypingOptions", RRF_RT_REG_DWORD, nullptr,
        &value, &size);
    return result == ERROR_SUCCESS ? value : 0;
}

BOOL WINAPI DllMain(HINSTANCE instance, DWORD reason, void*) {
    if (reason == DLL_PROCESS_ATTACH) {
        module = instance;
        DisableThreadLibraryCalls(instance);
    }
    return TRUE;
}

STDAPI DllGetClassObject(REFCLSID service, REFIID id, void** object) {
    if (!object) return E_INVALIDARG;
    *object = nullptr;
    if (!IsEqualCLSID(service, kTextServiceClass)) return CLASS_E_CLASSNOTAVAILABLE;
    return factory.QueryInterface(id, object);
}

STDAPI DllCanUnloadNow() {
    // The Swift runtime in the core cannot be unloaded.
    return S_FALSE;
}

STDAPI DllRegisterServer() {
    WCHAR path[MAX_PATH];
    const DWORD length = GetModuleFileNameW(module, path, MAX_PATH);
    if (length == 0 || length >= MAX_PATH) return SELFREG_E_CLASS;
    const HRESULT started = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    HRESULT result = registerClass(path) ? registerService(path) : SELFREG_E_CLASS;
    if (FAILED(result)) unregisterService();
    if (SUCCEEDED(started)) CoUninitialize();
    return result;
}

STDAPI DllUnregisterServer() {
    const HRESULT started = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    unregisterService();
    if (SUCCEEDED(started)) CoUninitialize();
    const LSTATUS result = RegDeleteTreeW(HKEY_LOCAL_MACHINE, kClassKey);
    return result == ERROR_SUCCESS || result == ERROR_FILE_NOT_FOUND ? S_OK : SELFREG_E_CLASS;
}
