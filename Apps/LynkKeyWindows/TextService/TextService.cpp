#include "TextService.h"

#include <inputscope.h>
#include <wchar.h>

#include <initializer_list>
#include <new>

#include "DisplayAttribute.h"
#include "Globals.h"

namespace {

// GUID_PROP_INPUTSCOPE, which inputscope.h declares and no library of the SDK holds.
constexpr GUID kInputScope = {
    0x1713dd5a, 0x68e7, 0x4a5b, {0x9a, 0xf6, 0x59, 0x2a, 0x59, 0x5c, 0x77, 0x8d}};

// Runs `TextService::edit` with the lock the app gives.
class EditSession final : public ITfEditSession {
public:
    EditSession(TextService* service, ITfContext* context, TextService::Work work, UINT32 key)
        : service_(service), context_(context), work_(work), key_(key) {
        service_->AddRef();
        context_->AddRef();
    }

    STDMETHODIMP QueryInterface(REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, IID_ITfEditSession))
            return E_NOINTERFACE;
        *object = static_cast<ITfEditSession*>(this);
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&references_); }
    STDMETHODIMP_(ULONG) Release() override {
        const LONG left = InterlockedDecrement(&references_);
        if (left == 0) delete this;
        return left;
    }

    STDMETHODIMP DoEditSession(TfEditCookie cookie) override {
        return service_->edit(cookie, context_, work_, key_, consumed);
    }

    bool consumed = false;

private:
    ~EditSession() {
        context_->Release();
        service_->Release();
    }

    LONG references_ = 1;
    TextService* service_;
    ITfContext* context_;
    TextService::Work work_;
    UINT32 key_;
};

// Ends one word as it is, whatever is typed by the time the app allows it.
class EndSession final : public ITfEditSession {
public:
    // Takes over the reference to `composition`.
    explicit EndSession(ITfComposition* composition) : composition_(composition) {
        InterlockedIncrement(&objects);
    }

    STDMETHODIMP QueryInterface(REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, IID_ITfEditSession))
            return E_NOINTERFACE;
        *object = static_cast<ITfEditSession*>(this);
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&references_); }
    STDMETHODIMP_(ULONG) Release() override {
        const LONG left = InterlockedDecrement(&references_);
        if (left == 0) delete this;
        return left;
    }

    STDMETHODIMP DoEditSession(TfEditCookie cookie) override {
        composition_->EndComposition(cookie);
        return S_OK;
    }

private:
    ~EndSession() {
        composition_->Release();
        InterlockedDecrement(&objects);
    }

    LONG references_ = 1;
    ITfComposition* composition_;
};

// The character of `key` on a US keyboard for what the Vietnamese layout of Windows has other
// characters on: ă, â, ê, đ, ₫ and marks in the digit row and at the brackets. 0 for other keys.
WCHAR onUSKeyboard(WPARAM key, bool shift) {
    if (key >= '0' && key <= '9') return shift ? L")!@#$%^&*("[key - '0'] : static_cast<WCHAR>(key);
    switch (key) {
    case VK_OEM_1: return shift ? L':' : L';';
    case VK_OEM_PLUS: return shift ? L'+' : L'=';
    case VK_OEM_COMMA: return shift ? L'<' : L',';
    case VK_OEM_MINUS: return shift ? L'_' : L'-';
    case VK_OEM_PERIOD: return shift ? L'>' : L'.';
    case VK_OEM_2: return shift ? L'?' : L'/';
    case VK_OEM_3: return shift ? L'~' : L'`';
    case VK_OEM_4: return shift ? L'{' : L'[';
    case VK_OEM_5: return shift ? L'|' : L'\\';
    case VK_OEM_6: return shift ? L'}' : L']';
    case VK_OEM_7: return shift ? L'"' : L'\'';
    default: return 0;
    }
}

constexpr WCHAR kOpenWord[] = L"LynkKey.OpenWord";

// Posted to the relay window: a key, or a click in the field that has the focus.
constexpr UINT kKeyAfterWord = WM_APP, kClickAfterWord = WM_APP + 1;
// Each goes round this many times, a step of 2 further every time.
constexpr UINT kLastRound = 2 * 5;

bool isDown(int key) { return (GetKeyState(key) & 0x8000) != 0; }

// Windows may use the layout of the language rather than the one of the profile (Module.cpp).
bool isVietnameseLayout(HKL layout) {
    return LOWORD(layout) == kLanguage && HIWORD(layout) == kLanguage;
}

// A field of the old kind, which gets its text from Windows as messages of an input method. Edge,
// Chrome and the apps built on them call themselves the same but tell and take text at once.
bool isOldField(ITfContext* context) {
    TF_STATUS status = {};
    if (FAILED(context->GetStatus(&status)) || !(status.dwStaticFlags & TF_SS_TRANSITORY))
        return false;
    WCHAR name[8] = L"";
    const HWND field = GetFocus();
    return !field || !GetClassNameW(field, name, ARRAYSIZE(name)) || wcscmp(name, L"Chrome_") != 0;
}

// The one that is on in this thread.
thread_local TextService* current = nullptr;

// Tells the app (InputSources.cs) whether Lynk Key is the keyboard of this thread: Windows does not tell
// one app of the keyboard of another when both are of one language. The title of a window that nobody
// sees; it has nothing of this library, which may be gone before the thread is.
void tell(bool isOn) {
    constexpr const WCHAR* kTitles[] = {L"LynkKey.Off", L"LynkKey.On"};
    for (const WCHAR* title : kTitles) {
        HWND mark = nullptr;
        while ((mark = FindWindowExW(HWND_MESSAGE, mark, L"STATIC", title)) != nullptr) {
            if (GetWindowThreadProcessId(mark, nullptr) != GetCurrentThreadId()) continue;
            SetWindowTextW(mark, kTitles[isOn]);
            return;
        }
    }
    CreateWindowExW(
        0, L"STATIC", kTitles[isOn], 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr,
        GetModuleHandleW(nullptr), nullptr);
}

template <typename Interface>
void drop(Interface*& object) {
    if (Interface* old = object) {
        object = nullptr;
        old->Release();
    }
}

}  // namespace

TextService::TextService() { InterlockedIncrement(&objects); }

TextService::~TextService() { InterlockedDecrement(&objects); }

// MARK: - IUnknown

STDMETHODIMP TextService::QueryInterface(REFIID id, void** object) {
    if (!object) return E_INVALIDARG;
    *object = nullptr;
    if (IsEqualIID(id, IID_IUnknown) || IsEqualIID(id, IID_ITfTextInputProcessor) ||
        IsEqualIID(id, IID_ITfTextInputProcessorEx)) {
        *object = static_cast<ITfTextInputProcessorEx*>(this);
    } else if (IsEqualIID(id, IID_ITfKeyEventSink)) {
        *object = static_cast<ITfKeyEventSink*>(this);
    } else if (IsEqualIID(id, IID_ITfCompositionSink)) {
        *object = static_cast<ITfCompositionSink*>(this);
    } else if (IsEqualIID(id, IID_ITfThreadMgrEventSink)) {
        *object = static_cast<ITfThreadMgrEventSink*>(this);
    } else if (IsEqualIID(id, IID_ITfDisplayAttributeProvider)) {
        *object = static_cast<ITfDisplayAttributeProvider*>(this);
    } else {
        return E_NOINTERFACE;
    }
    AddRef();
    return S_OK;
}

STDMETHODIMP_(ULONG) TextService::AddRef() { return InterlockedIncrement(&references_); }

STDMETHODIMP_(ULONG) TextService::Release() {
    const LONG left = InterlockedDecrement(&references_);
    if (left == 0) delete this;
    return left;
}

// MARK: - On and off

STDMETHODIMP TextService::Activate(ITfThreadMgr* manager, TfClientId client) {
    return ActivateEx(manager, client, 0);
}

STDMETHODIMP TextService::ActivateEx(ITfThreadMgr* manager, TfClientId client, DWORD) {
    if (manager_) Deactivate();
    manager_ = manager;
    manager_->AddRef();
    client_ = client;

    ITfKeystrokeMgr* keys = nullptr;
    HRESULT result = manager_->QueryInterface(IID_ITfKeystrokeMgr, reinterpret_cast<void**>(&keys));
    if (SUCCEEDED(result)) {
        result = keys->AdviseKeyEventSink(client_, static_cast<ITfKeyEventSink*>(this), TRUE);
        keys->Release();
    }
    if (FAILED(result)) {
        Deactivate();
        return result;
    }

    // Without these two Lynk Key still types; a word may stay open longer, or be underlined.
    ITfSource* source = nullptr;
    if (SUCCEEDED(manager_->QueryInterface(IID_ITfSource, reinterpret_cast<void**>(&source)))) {
        if (FAILED(source->AdviseSink(
                IID_ITfThreadMgrEventSink, static_cast<ITfThreadMgrEventSink*>(this),
                &focusCookie_)))
            focusCookie_ = TF_INVALID_COOKIE;
        source->Release();
    }
    ITfCategoryMgr* categories = nullptr;
    if (SUCCEEDED(CoCreateInstance(
            CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr,
            reinterpret_cast<void**>(&categories)))) {
        if (FAILED(categories->RegisterGUID(kPlainText, &plainText_)))
            plainText_ = TF_INVALID_GUIDATOM;
        categories->Release();
    }
    relay_ = CreateWindowExW(
        0, L"STATIC", nullptr, 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, module, nullptr);
    if (relay_)
        SetWindowLongPtrW(relay_, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(&TextService::relay));
    current = this;
    hook_ = SetWindowsHookExW(WH_GETMESSAGE, watchMessages, nullptr, GetCurrentThreadId());
    options_ = writtenOptions();
    typing_.setOptions(options_);
    tell(true);
    return S_OK;
}

STDMETHODIMP TextService::Deactivate() {
    leaveWord();
    if (relay_) DestroyWindow(relay_);
    relay_ = nullptr;
    if (hook_) UnhookWindowsHookEx(hook_);
    hook_ = nullptr;
    if (current == this) current = nullptr;
    if (!manager_) return S_OK;
    tell(false);
    ITfKeystrokeMgr* keys = nullptr;
    if (SUCCEEDED(manager_->QueryInterface(IID_ITfKeystrokeMgr, reinterpret_cast<void**>(&keys)))) {
        keys->UnadviseKeyEventSink(client_);
        keys->Release();
    }
    if (focusCookie_ != TF_INVALID_COOKIE) {
        ITfSource* source = nullptr;
        if (SUCCEEDED(manager_->QueryInterface(IID_ITfSource, reinterpret_cast<void**>(&source)))) {
            source->UnadviseSink(focusCookie_);
            source->Release();
        }
        focusCookie_ = TF_INVALID_COOKIE;
    }
    drop(manager_);
    client_ = TF_CLIENTID_NULL;
    return S_OK;
}

// MARK: - Keys

// What `key` means for the word. Shortcuts, arrows and the like only leave it (D4).
TextService::Key TextService::read(WPARAM key, LPARAM info) const {
    Key result;
    switch (key) {
    case VK_SHIFT:
    case VK_CAPITAL:
    case VK_NUMLOCK:
    case VK_PROCESSKEY:
    case VK_PACKET:
        // VK_PROCESSKEY: a key Lynk Key took before. VK_PACKET carries text another program made:
        // it is not typed.
        result.isNothing = key != VK_PACKET;
        return result;
    default: break;
    }
    // AltGr is Ctrl and Alt together and types a character.
    const bool control = isDown(VK_CONTROL), alt = isDown(VK_MENU);
    if (control != alt || isDown(VK_LWIN) || isDown(VK_RWIN)) return result;
    if (key == VK_BACK) {
        result.work = control ? Work::leave : Work::backspace;
        return result;
    }
    if (key == VK_RETURN || key == VK_TAB) {
        result.work = Work::endWord;
        return result;
    }
    BYTE state[256];
    if (!GetKeyboardState(state)) return result;
    const HKL layout = GetKeyboardLayout(0);
    WCHAR text[8] = {};
    // 4: leaves a dead key of the layout as it is (Windows 10 1607 and later).
    const int count = ToUnicodeEx(
        static_cast<UINT>(key), (info >> 16) & 0xFF, state, text, ARRAYSIZE(text), 4,
        layout);
    if (isVietnameseLayout(layout) && !control) {
        if (const WCHAR character = onUSKeyboard(key, isDown(VK_SHIFT))) {
            result.isTranslated = count != 1 || character != text[0];
            result.work = Work::type;
            result.character = character;
            return result;
        }
    }
    if (count != 1 || text[0] < 0x20 || text[0] == 0x7F) return result;
    result.work = Work::type;
    result.character = text[0];
    return result;
}

// Not in a password or a field that takes no text.
bool TextService::canType(ITfContext* context) const {
    if (!context || !typing_.ready()) return false;
    TF_STATUS status = {};
    if (SUCCEEDED(context->GetStatus(&status)) && (status.dwDynamicFlags & TF_SD_READONLY))
        return false;
    ITfCompartmentMgr* compartments = nullptr;
    if (FAILED(context->QueryInterface(
            IID_ITfCompartmentMgr, reinterpret_cast<void**>(&compartments))))
        return true;
    bool isDisabled = false;
    for (const GUID& id : {GUID_COMPARTMENT_KEYBOARD_DISABLED, GUID_COMPARTMENT_EMPTYCONTEXT}) {
        ITfCompartment* compartment = nullptr;
        if (FAILED(compartments->GetCompartment(id, &compartment))) continue;
        VARIANT value;
        VariantInit(&value);
        if (compartment->GetValue(&value) == S_OK && value.vt == VT_I4 && value.lVal != 0)
            isDisabled = true;
        VariantClear(&value);
        compartment->Release();
    }
    compartments->Release();
    return !isDisabled;
}

STDMETHODIMP TextService::OnTestKeyDown(
    ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) {
    if (!eaten) return E_INVALIDARG;
    *eaten = FALSE;
    const Key read = this->read(key, info);
    if (read.isNothing) return S_OK;
    prepare(context, read);
    if (!canType(context)) return S_OK;
    if (isWordOpen() || (read.work == Work::endWord && typing_.wantsEnd())) {
        // Keys the app is to get end the word first: apps read their text at the key.
        *eaten = read.work == Work::type || read.work == Work::backspace ||
                 endBefore(context, read.work, key, info);
        if (read.work == Work::endWord) endedBy_ = key;
        return S_OK;
    }
    if (read.work == Work::type && (read.isTranslated || typing_.wants(read.character))) {
        *eaten = TRUE;
        return S_OK;
    }
    passBy(read, key);
    return S_OK;
}

// Before each key, at whichever of the two calls the app makes first: some make only the second.
void TextService::prepare(ITfContext* context, const Key& read) {
    endedIn_ = nullptr;
    // A word that goes on in another context would edit the wrong text.
    if ((composition_ && context != context_) || (plainIn_ && context != plainIn_)) leaveWord();
    if (!isWordOpen()) {
        // Settings change between words, so a word follows one set of them.
        const UINT32 options = writtenOptions();
        if (options != options_) typing_.setOptions(options_ = options);
    }
    // A click elsewhere in the text: the key belongs there.
    if (composition_ && tellsCaret_ && canType(context) &&
        read.work != Work::leave)
        run(context, Work::checkCaret, 0);
    if (plainIn_ && canType(context) && read.work != Work::leave)
        run(context, Work::checkCaret, read.work == Work::backspace);
}

// Tells the core of a key that goes to the app with no word open: it remembers the last word for a
// Backspace into it, and where a very long word ends.
void TextService::passBy(const Key& read, WPARAM key) {
    Edit ignored;
    switch (read.work) {
    case Work::type: typing_.type(read.character, nullptr, 0, ignored); break;
    case Work::backspace: typing_.backspace(ignored); break;
    default:
        // The second call for the key that ended the word is no other key.
        if (key == endedBy_) return;
        typing_.leave(ignored);
    }
    endedBy_ = 0;
}

// Ends the word before the app gets `key`; true when the app is to get it later, by itself.
bool TextService::endBefore(ITfContext* context, Work work, WPARAM key, LPARAM info) {
    const bool isOld = isOldField(context);
    run(context, work, 0);
    if (!isOld || composition_ || key == VK_CONTROL || key == VK_MENU || key == VK_LWIN ||
        key == VK_RWIN || key == VK_PACKET)
        return false;
    // The word is still on its way to such a field, and Return would get there first.
    if (!relay_) return false;
    afterWord(kKeyAfterWord, key, info);
    return true;
}

// Gives a field of the old kind a key or a click once it has the word, and before the keys typed
// since: posted messages come before those, and the word is a few of them away.
void TextService::afterWord(UINT message, WPARAM key, LPARAM info) {
    PostMessageW(relay_, message, key, info);
}

LRESULT CALLBACK TextService::relay(HWND window, UINT message, WPARAM key, LPARAM info) {
    if (message < kKeyAfterWord || message > kClickAfterWord + kLastRound)
        return DefWindowProcW(window, message, key, info);
    if (message < kKeyAfterWord + kLastRound) {
        PostMessageW(window, message + 2, key, info);
        return 0;
    }
    const HWND field = GetFocus();
    if (!field) return 0;
    if (message == kKeyAfterWord + kLastRound) {
        const bool isSystemKey = (HIWORD(info) & KF_ALTDOWN) != 0;
        PostMessageW(field, isSystemKey ? WM_SYSKEYDOWN : WM_KEYDOWN, key, info);
        return 0;
    }
    PostMessageW(field, WM_LBUTTONDOWN, key, info);
    // The release came with the click; otherwise it is still to come.
    if (!isDown(VK_LBUTTON)) PostMessageW(field, WM_LBUTTONUP, key & ~MK_LBUTTON, info);
    return 0;
}

// A button of the mouse went down, or the left one up: with a word open in an old field Windows may
// keep the first of these to itself.
void TextService::click(MSG& message) {
    const bool isRelease = message.message == WM_LBUTTONUP;
    const bool wasEnded = isRelease && endedIn_ && endedIn_ == message.hwnd;
    endedIn_ = nullptr;
    // D20: a click forgets the last word.
    if (!composition_ && !isRelease) leaveWord();
    if (!wasEnded && (!context_ || !isOldField(context_))) return;
    // A field of the old kind keeps an open word and the caret after it. The word ends, and the
    // click comes once the field has it.
    if (context_) run(context_, Work::leave, 0);
    if (!relay_ || message.hwnd != GetFocus() ||
        (message.message != WM_LBUTTONDOWN && !isRelease))
        return;
    afterWord(kClickAfterWord, message.wParam | MK_LBUTTON, message.lParam);
    message.message = WM_NULL;
}

// What the text service is not asked about, on its thread only.
LRESULT CALLBACK TextService::watchMessages(int code, WPARAM isRemoved, LPARAM info) {
    MSG* message = reinterpret_cast<MSG*>(info);
    if (code != HC_ACTION || !current) return CallNextHookEx(nullptr, code, isRemoved, info);
    if (message->message == WM_CHAR && !isDown(VK_CONTROL) &&
        isVietnameseLayout(GetKeyboardLayout(0))) {
        // Passwords and apps that turn input methods off get their characters straight from the
        // layout: theirs become those of a US keyboard too.
        const UINT key = MapVirtualKeyExW(
            (message->lParam >> 16) & 0xFF, MAPVK_VSC_TO_VK, GetKeyboardLayout(0));
        if (const WCHAR character = onUSKeyboard(key, isDown(VK_SHIFT)))
            message->wParam = character;
    } else if (
        isRemoved == PM_REMOVE &&
        (message->message == WM_LBUTTONDOWN || message->message == WM_LBUTTONUP ||
         message->message == WM_RBUTTONDOWN || message->message == WM_MBUTTONDOWN)) {
        current->click(*message);
    }
    return CallNextHookEx(nullptr, code, isRemoved, info);
}

STDMETHODIMP TextService::OnKeyDown(ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) {
    if (!eaten) return E_INVALIDARG;
    *eaten = FALSE;
    const Key read = this->read(key, info);
    if (read.isNothing) return S_OK;
    prepare(context, read);
    if (!canType(context)) return S_OK;
    if (read.work == Work::type || (read.work == Work::backspace && isWordOpen())) {
        endedBy_ = 0;
        *eaten = run(context, read.work, read.character);
        // One edit takes away what the bar added since, the next puts the word right.
        for (int i = 0; owedKey_ && i < 4; ++i) run(context, Work::settle, 0);
        owedKey_ = 0;
    } else if (isWordOpen() || (read.work == Work::endWord && typing_.wantsEnd())) {
        run(context, read.work, 0);
        if (read.work == Work::endWord) endedBy_ = key;
    } else {
        passBy(read, key);
    }
    return S_OK;
}

STDMETHODIMP TextService::OnTestKeyUp(ITfContext*, WPARAM, LPARAM, BOOL* eaten) {
    if (!eaten) return E_INVALIDARG;
    *eaten = FALSE;
    return S_OK;
}

STDMETHODIMP TextService::OnKeyUp(ITfContext*, WPARAM, LPARAM, BOOL* eaten) {
    if (!eaten) return E_INVALIDARG;
    *eaten = FALSE;
    return S_OK;
}

STDMETHODIMP TextService::OnPreservedKey(ITfContext*, REFGUID, BOOL* eaten) {
    if (!eaten) return E_INVALIDARG;
    *eaten = FALSE;
    return S_OK;
}

STDMETHODIMP TextService::OnSetFocus(BOOL foreground) {
    if (!foreground) leaveWord();
    return S_OK;
}

// Whether the key was used up.
bool TextService::run(ITfContext* context, Work work, UINT32 key) {
    auto* session = new (std::nothrow) EditSession(this, context, work, key);
    if (!session) return false;
    HRESULT result = E_FAIL;
    const HRESULT asked = context->RequestEditSession(
        client_, session, TF_ES_SYNC | TF_ES_READWRITE, &result);
    const bool isDone = SUCCEEDED(asked) && SUCCEEDED(result);
    const bool consumed = isDone && session->consumed;
    session->Release();
    // The app gets the key by itself, so the word on screen is no longer the core's.
    if (!isDone && work != Work::checkCaret) leaveWord();
    return consumed;
}

// The word stays as shown: a click, another field, another app.
void TextService::leaveWord() {
    Edit ignored;
    typing_.leave(ignored);
    ITfComposition* composition = composition_;
    ITfContext* context = context_;
    composition_ = nullptr;
    context_ = nullptr;
    leavePlainWord();
    markWord(nullptr);
    if (composition && context) {
        if (auto* session = new (std::nothrow) EndSession(composition)) {
            composition = nullptr;
            HRESULT result = E_FAIL;
            // The app may be in the middle of its own edit: then this waits for its end.
            context->RequestEditSession(
                client_, session, TF_ES_ASYNCDONTCARE | TF_ES_READWRITE, &result);
            session->Release();
        }
    }
    drop(composition);
    drop(context);
}

// MARK: - The app's text

HRESULT TextService::edit(
    TfEditCookie cookie, ITfContext* context, Work work, UINT32 key, bool& consumed) {
    Edit edit;
    if (!isWordOpen() && work != Work::checkCaret) startsPlainly_ = isAddress(cookie, context);
    switch (work) {
    case Work::checkCaret:
        if (composition_ && !isCaretAtEnd(cookie, context)) {
            typing_.leave(edit);
            endComposition(cookie);
        }
        if (plainIn_ && !isPlainWordThere(cookie, context, key != 0)) {
            typing_.leave(edit);
            leavePlainWord();
        }
        return S_OK;
    case Work::type: {
        if (!isWordOpen() && isPassword(cookie, context)) {
            typing_.leave(edit);
            consumed = SUCCEEDED(insert(cookie, context, key));
            return S_OK;
        }
        WCHAR before[40];
        const LONG length =
            isWordOpen() ? 0 : readBefore(cookie, context, before, ARRAYSIZE(before));
        typing_.type(key, before, length, edit);
        break;
    }
    case Work::backspace: typing_.backspace(edit); break;
    case Work::endWord:
        // Return takes what the bar added too, so the word stays as it is.
        if (plainIn_ && !isPlainWordThere(cookie, context, true)) typing_.leave(edit);
        else typing_.endWord(edit);
        break;
    case Work::settle: {
        const HRESULT settled = settle(cookie, context);
        if (FAILED(settled)) {
            typing_.leave(edit);
            leavePlainWord();
        }
        if (settled != S_FALSE) owedKey_ = 0;
        return S_OK;
    }
    case Work::leave: typing_.leave(edit); break;
    }
    const HRESULT result =
        apply(cookie, context, edit, work == Work::type ? static_cast<WCHAR>(key) : 0);
    if (FAILED(result)) {
        // The text of the app and of the core differ now: start over with the next key.
        Edit ignored;
        typing_.leave(ignored);
        endComposition(cookie);
        leavePlainWord();
    }
    consumed = SUCCEEDED(result) && edit.consumed();
    if (owedKey_) {
        consumed = true;
        return S_OK;
    }
    // The app was told that this key is taken, so it must not come back to it.
    if (work == Work::type && !consumed) consumed = SUCCEEDED(insert(cookie, context, key));
    return S_OK;
}

// Types `key` as it is.
HRESULT TextService::insert(TfEditCookie cookie, ITfContext* context, UINT32 key) {
    ITfInsertAtSelection* insert = nullptr;
    HRESULT result =
        context->QueryInterface(IID_ITfInsertAtSelection, reinterpret_cast<void**>(&insert));
    if (FAILED(result)) return result;
    const WCHAR text = static_cast<WCHAR>(key);
    ITfRange* range = nullptr;
    result = insert->InsertTextAtSelection(cookie, 0, &text, 1, &range);
    if (SUCCEEDED(result) && range) placeCaretAfter(cookie, context, range);
    if (range) range->Release();
    insert->Release();
    return result;
}

HRESULT TextService::apply(
    TfEditCookie cookie, ITfContext* context, const Edit& edit, WCHAR key) {
    if (plainIn_ || (!composition_ && startsPlainly_))
        return applyPlainly(cookie, context, edit, key);
    if (edit.hasText()) {
        if (!composition_) {
            const HRESULT begun = begin(cookie, context, edit.taken());
            if (FAILED(begun)) return begun;
        }
        ITfRange* range = nullptr;
        HRESULT result = composition_->GetRange(&range);
        if (FAILED(result)) return result;
        result = range->SetText(cookie, 0, edit.text, edit.length());
        if (SUCCEEDED(result)) {
            ITfProperty* property = nullptr;
            if (plainText_ != TF_INVALID_GUIDATOM && edit.length() > 0 &&
                SUCCEEDED(context->GetProperty(GUID_PROP_ATTRIBUTE, &property))) {
                VARIANT value;
                VariantInit(&value);
                value.vt = VT_I4;
                value.lVal = static_cast<LONG>(plainText_);
                if (edit.ends())
                    property->Clear(cookie, range);
                else
                    property->SetValue(cookie, range, &value);
                property->Release();
            }
            placeCaretAfter(cookie, context, range);
            tellsCaret_ = !isOldField(context) && isCaretAtEnd(cookie, context);
        }
        range->Release();
        if (FAILED(result)) return result;
    }
    if (edit.ends()) endComposition(cookie);
    return S_OK;
}

// Puts the word into the text itself. The address bar completes what is typed and selects what it added, which
// the next letter replaces, as it would without Lynk Key.
//
// The bar loses count when letters before what it added change together with it. The key takes the place of
// that first, as it is, and `settle` then puts the word right in an edit of its own.
HRESULT TextService::applyPlainly(
    TfEditCookie cookie, ITfContext* context, const Edit& edit, WCHAR key) {
    HRESULT result = S_OK;
    if (edit.hasText()) {
        // Only what differs is touched: a letter at the end is typed like any other.
        LONG same = 0;
        const LONG old = plainIn_ ? plainLength_ : edit.taken();
        if (plainIn_)
            while (same < old && same < edit.length() && plainWord_[same] == edit.text[same]) ++same;
        TF_SELECTION selection = {};
        ULONG count = 0;
        result = context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count);
        if (SUCCEEDED(result) && (count == 0 || !selection.range)) result = E_FAIL;
        BOOL isEmpty = TRUE;
        if (SUCCEEDED(result) && old > same) result = selection.range->IsEmpty(cookie, &isEmpty);
        if (SUCCEEDED(result) && !isEmpty) {
            if (key) result = selection.range->SetText(cookie, 0, &key, 1);
            if (key && SUCCEEDED(result)) {
                placeCaretAfter(cookie, context, selection.range);
                owed_ = edit;
                owedSame_ = same;
                owedOld_ = old;
                owedKey_ = key;
            }
            selection.range->Release();
            return key ? result : E_FAIL;
        }
        if (SUCCEEDED(result) && old > same) {
            LONG moved = 0;
            result = selection.range->ShiftStart(cookie, same - old, &moved, nullptr);
            if (SUCCEEDED(result) && moved != same - old) result = E_FAIL;
        }
        if (SUCCEEDED(result) && (old > same || edit.length() > same))
            result = selection.range->SetText(cookie, 0, edit.text + same, edit.length() - same);
        if (SUCCEEDED(result)) {
            placeCaretAfter(cookie, context, selection.range);
            keepPlainWord(context, edit);
        }
        if (selection.range) selection.range->Release();
    }
    if (edit.ends()) leavePlainWord();
    return result;
}

// Puts `owed_` in place of the end of the word and the key after it. S_FALSE: not yet, only what the
// bar added is gone.
HRESULT TextService::settle(TfEditCookie cookie, ITfContext* context) {
    TF_SELECTION selection = {};
    ULONG count = 0;
    HRESULT result = context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count);
    if (FAILED(result) || count == 0 || !selection.range) return E_FAIL;
    BOOL isEmpty = FALSE;
    LONG moved = 0;
    const LONG back = owedOld_ - owedSame_ + 1;
    WCHAR last = 0;
    ULONG read = 0;
    result = selection.range->IsEmpty(cookie, &isEmpty);
    if (SUCCEEDED(result) && !isEmpty) {
        // The bar completed the word again at once ("goo" + "gle", once "google" was typed there). In
        // the same edit as the word, Edge and Chrome would put that after the text and not in its place.
        result = selection.range->SetText(cookie, 0, L"", 0);
        if (SUCCEEDED(result)) placeCaretAfter(cookie, context, selection.range);
        selection.range->Release();
        return SUCCEEDED(result) ? S_FALSE : result;
    }
    // Only when the bar took the key as it was given.
    if (SUCCEEDED(result)) result = selection.range->ShiftStart(cookie, -1, &moved, nullptr);
    if (SUCCEEDED(result)) result = selection.range->GetText(cookie, 0, &last, 1, &read);
    if (SUCCEEDED(result) && (moved != -1 || read != 1 || last != owedKey_)) result = E_FAIL;
    if (SUCCEEDED(result)) result = selection.range->ShiftStart(cookie, 1 - back, &moved, nullptr);
    if (SUCCEEDED(result) && moved != 1 - back) result = E_FAIL;
    if (SUCCEEDED(result)) {
        WCHAR text[ARRAYSIZE(owed_.text) + 1];
        LONG length = owed_.length() - owedSame_;
        memcpy(text, owed_.text + owedSame_, sizeof(WCHAR) * length);
        // A key that only ended the word comes after it.
        if (!owed_.consumed()) text[length++] = owedKey_;
        result = selection.range->SetText(cookie, 0, text, length);
    }
    if (SUCCEEDED(result)) {
        placeCaretAfter(cookie, context, selection.range);
        keepPlainWord(context, owed_);
        if (owed_.ends()) leavePlainWord();
    }
    selection.range->Release();
    return result;
}

void TextService::keepPlainWord(ITfContext* context, const Edit& edit) {
    plainLength_ = edit.length();
    memcpy(plainWord_, edit.text, sizeof(WCHAR) * plainLength_);
    if (!plainIn_) (plainIn_ = context)->AddRef();
}

void TextService::leavePlainWord() {
    drop(plainIn_);
    plainLength_ = 0;
}

// Whether the word still ends where typing goes on. Backspace takes away what the address bar added and
// selected, and leaves the word.
bool TextService::isPlainWordThere(TfEditCookie cookie, ITfContext* context, bool isErasing) {
    TF_SELECTION selection = {};
    ULONG count = 0;
    if (FAILED(context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count)) ||
        count == 0 || !selection.range)
        return false;
    BOOL isEmpty = FALSE;
    bool isThere = SUCCEEDED(selection.range->IsEmpty(cookie, &isEmpty)) && (isEmpty || !isErasing);
    LONG moved = 0;
    if (isThere)
        isThere = SUCCEEDED(selection.range->Collapse(cookie, TF_ANCHOR_START)) &&
                  SUCCEEDED(selection.range->ShiftStart(cookie, -plainLength_, &moved, nullptr)) &&
                  moved == -plainLength_;
    if (isThere) {
        WCHAR text[ARRAYSIZE(plainWord_)];
        ULONG read = 0;
        isThere = SUCCEEDED(selection.range->GetText(cookie, 0, text, plainLength_, &read)) &&
                  static_cast<LONG>(read) == plainLength_ && wmemcmp(text, plainWord_, read) == 0;
    }
    selection.range->Release();
    return isThere;
}

// Starts the composition over the selection and the `taken` units before it.
HRESULT TextService::begin(TfEditCookie cookie, ITfContext* context, LONG taken) {
    ITfInsertAtSelection* insert = nullptr;
    ITfContextComposition* compositions = nullptr;
    ITfRange* range = nullptr;
    HRESULT result =
        context->QueryInterface(IID_ITfInsertAtSelection, reinterpret_cast<void**>(&insert));
    if (SUCCEEDED(result))
        result = insert->InsertTextAtSelection(cookie, TF_IAS_QUERYONLY, nullptr, 0, &range);
    if (SUCCEEDED(result) && !range) result = E_FAIL;
    if (SUCCEEDED(result) && taken > 0) {
        LONG moved = 0;
        result = range->ShiftStart(cookie, -taken, &moved, nullptr);
        if (SUCCEEDED(result) && moved != -taken) result = E_FAIL;
    }
    if (SUCCEEDED(result))
        result = context->QueryInterface(
            IID_ITfContextComposition, reinterpret_cast<void**>(&compositions));
    if (SUCCEEDED(result))
        result = compositions->StartComposition(
            cookie, range, static_cast<ITfCompositionSink*>(this), &composition_);
    // Without an error, no composition means that the app refused it.
    if (SUCCEEDED(result) && !composition_) result = E_FAIL;
    if (SUCCEEDED(result)) {
        drop(context_);
        context_ = context;
        context_->AddRef();
        if (isOldField(context)) markWord(GetFocus());
    }
    if (compositions) compositions->Release();
    if (range) range->Release();
    if (insert) insert->Release();
    return result;
}

// Whether the caret is right after the word, with nothing selected.
bool TextService::isCaretAtEnd(TfEditCookie cookie, ITfContext* context) {
    ITfRange* range = nullptr;
    if (FAILED(composition_->GetRange(&range))) return false;
    TF_SELECTION selection = {};
    ULONG count = 0;
    bool isAtEnd = false;
    if (SUCCEEDED(context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count)) &&
        count == 1 && selection.range) {
        BOOL isEmpty = FALSE;
        LONG order = 1;
        isAtEnd = SUCCEEDED(selection.range->IsEmpty(cookie, &isEmpty)) && isEmpty &&
                  SUCCEEDED(selection.range->CompareEnd(cookie, range, TF_ANCHOR_END, &order)) &&
                  order == 0;
    }
    if (selection.range) selection.range->Release();
    range->Release();
    return isAtEnd;
}

// Whether the app says that the text at the caret is a password or a PIN.
bool TextService::isPassword(TfEditCookie cookie, ITfContext* context) {
    return hasScope(
        cookie, context,
        {IS_PASSWORD, IS_NUMERIC_PASSWORD, IS_NUMERIC_PIN, IS_ALPHANUMERIC_PIN, IS_ALPHANUMERIC_PIN_SET});
}

// The address bar of Edge, Chrome and the browsers built on them.
bool TextService::isAddress(TfEditCookie cookie, ITfContext* context) {
    WCHAR name[24] = L"";
    const HWND window = GetFocus();
    return window && GetClassNameW(window, name, ARRAYSIZE(name)) &&
           wcscmp(name, L"Chrome_WidgetWin_1") == 0 && hasScope(cookie, context, {IS_URL});
}

bool TextService::hasScope(
    TfEditCookie cookie, ITfContext* context, std::initializer_list<int> wanted) {
    ITfReadOnlyProperty* property = nullptr;
    if (FAILED(context->GetAppProperty(kInputScope, &property)) || !property)
        return false;
    TF_SELECTION selection = {};
    ULONG count = 0;
    bool result = false;
    if (SUCCEEDED(context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count)) &&
        count == 1 && selection.range) {
        VARIANT value;
        VariantInit(&value);
        ITfInputScope* scope = nullptr;
        if (property->GetValue(cookie, selection.range, &value) == S_OK &&
            value.vt == VT_UNKNOWN && value.punkVal &&
            SUCCEEDED(value.punkVal->QueryInterface(
                IID_ITfInputScope, reinterpret_cast<void**>(&scope)))) {
            InputScope* scopes = nullptr;
            UINT scopeCount = 0;
            if (SUCCEEDED(scope->GetInputScopes(&scopes, &scopeCount)) && scopes) {
                for (UINT i = 0; i < scopeCount; ++i) {
                    for (const int one : wanted) result |= scopes[i] == one;
                }
                CoTaskMemFree(scopes);
            }
            scope->Release();
        }
        VariantClear(&value);
    }
    if (selection.range) selection.range->Release();
    property->Release();
    return result;
}

// The text right before the caret; none when something is selected or the app does not tell.
LONG TextService::readBefore(
    TfEditCookie cookie, ITfContext* context, WCHAR* text, LONG room) {
    // It only has the text of the composition.
    if (isOldField(context)) return 0;
    TF_SELECTION selection = {};
    ULONG count = 0;
    if (FAILED(context->GetSelection(cookie, TF_DEFAULT_SELECTION, 1, &selection, &count)) ||
        count == 0 || !selection.range)
        return 0;
    LONG length = 0;
    BOOL isEmpty = FALSE;
    LONG moved = 0;
    // What an address bar added is selected, and is not the user's.
    if (startsPlainly_) selection.range->Collapse(cookie, TF_ANCHOR_START);
    if (SUCCEEDED(selection.range->IsEmpty(cookie, &isEmpty)) && isEmpty &&
        SUCCEEDED(selection.range->ShiftStart(cookie, -room, &moved, nullptr)) && moved < 0) {
        ULONG read = 0;
        if (SUCCEEDED(selection.range->GetText(cookie, 0, text, room, &read)) &&
            static_cast<LONG>(read) == -moved)
            length = static_cast<LONG>(read);
    }
    selection.range->Release();
    return length;
}

void TextService::placeCaretAfter(TfEditCookie cookie, ITfContext* context, ITfRange* range) {
    ITfRange* caret = nullptr;
    if (FAILED(range->Clone(&caret))) return;
    caret->Collapse(cookie, TF_ANCHOR_END);
    TF_SELECTION selection = {};
    selection.range = caret;
    selection.style.ase = TF_AE_NONE;
    selection.style.fInterimChar = FALSE;
    context->SetSelection(cookie, 1, &selection);
    caret->Release();
}

void TextService::endComposition(TfEditCookie cookie) {
    if (composition_) {
        isEnding_ = true;
        composition_->EndComposition(cookie);
        isEnding_ = false;
    }
    drop(composition_);
    drop(context_);
    markWord(nullptr);
}

// Tells the app (WritingField.cs) of a word open in `field`, which gives its text without that word.
// What the app types there would come before or over it.
void TextService::markWord(HWND field) {
    if (openIn_ && openIn_ != field) RemovePropW(openIn_, kOpenWord);
    openIn_ = field;
    if (field) SetPropW(field, kOpenWord, reinterpret_cast<HANDLE>(1));
}

// The app ended the word: a click in it, or an edit of its own.
STDMETHODIMP TextService::OnCompositionTerminated(TfEditCookie, ITfComposition* composition) {
    if (isEnding_ || composition != composition_) return S_OK;
    // Windows ends the word at a press of the button that it keeps; the release tells where.
    if (context_ && isOldField(context_)) endedIn_ = GetFocus();
    Edit ignored;
    typing_.leave(ignored);
    drop(composition_);
    drop(context_);
    markWord(nullptr);
    return S_OK;
}

// MARK: - Focus

STDMETHODIMP TextService::OnInitDocumentMgr(ITfDocumentMgr*) { return S_OK; }
STDMETHODIMP TextService::OnUninitDocumentMgr(ITfDocumentMgr*) { return S_OK; }
STDMETHODIMP TextService::OnPushContext(ITfContext*) { return S_OK; }
STDMETHODIMP TextService::OnPopContext(ITfContext*) { return S_OK; }

STDMETHODIMP TextService::OnSetFocus(ITfDocumentMgr* focused, ITfDocumentMgr* previous) {
    if (focused != previous) leaveWord();
    return S_OK;
}

// MARK: - No underline

STDMETHODIMP TextService::EnumDisplayAttributeInfo(IEnumTfDisplayAttributeInfo** all) {
    if (!all) return E_INVALIDARG;
    *all = new (std::nothrow) PlainTextAttributes();
    return *all ? S_OK : E_OUTOFMEMORY;
}

STDMETHODIMP TextService::GetDisplayAttributeInfo(REFGUID id, ITfDisplayAttributeInfo** info) {
    if (!info) return E_INVALIDARG;
    *info = nullptr;
    if (!IsEqualGUID(id, kPlainText)) return E_INVALIDARG;
    *info = new (std::nothrow) PlainTextAttribute();
    return *info ? S_OK : E_OUTOFMEMORY;
}
