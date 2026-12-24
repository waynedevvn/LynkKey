// Types with the registered text service, as a person would, and reads the text back.
// Usage: TypingTest.exe [vni | apps | help | mistakes]
//   (none)  the fields of Windows, in this program, with the default settings
//   vni     the same fields, after the settings say VNI
//   apps    Notepad and Edge
//   help    Ctrl+Shift+R on text selected in Notepad, with the settings app running and a service
//           that answers every request with kAnswer
//   mistakes  a wrong word in Notepad is underlined at a pause, and a click on it leads to the right
//           one, with the settings app running
// Exit status: 0 all as expected, 1 not, 2 the machine cannot run it.
#include <windows.h>
#include <msctf.h>
#include <richedit.h>
#include <spellcheck.h>
#include <stdio.h>
#include <uiautomation.h>

#include <windowsx.h>
#include <wrl/client.h>

#include <string>
#include <vector>

#include "../TextService/Globals.h"

// From the library's Module.cpp, which this program does not link.
HINSTANCE module = nullptr;

using Microsoft::WRL::ComPtr;

namespace {

void pump(DWORD time) {
    const ULONGLONG end = GetTickCount64() + time;
    do {
        MSG message;
        while (PeekMessageW(&message, nullptr, 0, 0, PM_REMOVE)) {
            TranslateMessage(&message);
            DispatchMessageW(&message);
        }
        MsgWaitForMultipleObjects(0, nullptr, FALSE, 2, QS_ALLINPUT);
    } while (GetTickCount64() < end);
}

void send(WORD key, bool shift) {
    INPUT inputs[4] = {};
    int count = 0;
    const auto add = [&](WORD code, DWORD flags) {
        INPUT& input = inputs[count++];
        input.type = INPUT_KEYBOARD;
        input.ki.wVk = code;
        input.ki.wScan = static_cast<WORD>(MapVirtualKeyW(code, MAPVK_VK_TO_VSC));
        input.ki.dwFlags = flags | (code == VK_LEFT ? KEYEVENTF_EXTENDEDKEY : 0);
    };
    if (shift) add(VK_SHIFT, 0);
    add(key, 0);
    add(key, KEYEVENTF_KEYUP);
    if (shift) add(VK_SHIFT, KEYEVENTF_KEYUP);
    SendInput(count, inputs, sizeof(INPUT));
}

// '<' is Backspace, '\n' Return, '~' the left arrow; the others are US keys.
void type(const char* keys, DWORD gap) {
    const HKL layout = reinterpret_cast<HKL>(static_cast<ULONG_PTR>(0x04090409));
    for (const char* key = keys; *key; ++key) {
        switch (*key) {
        case '<': send(VK_BACK, false); break;
        case '\n': send(VK_RETURN, false); break;
        case '\t': send(VK_TAB, false); break;
        case '~': send(VK_LEFT, false); break;
        default: {
            const SHORT code = VkKeyScanExW(static_cast<WCHAR>(*key), layout);
            send(LOBYTE(code), (HIBYTE(code) & 1) != 0);
        }
        }
        // Without a gap all the keys wait for the app at once.
        if (gap) pump(gap);
    }
    pump(gap ? 150 : 600);
}

std::string utf8(const std::wstring& text) {
    std::string result(text.size() * 3 + 1, 0);
    const int size = WideCharToMultiByte(
        CP_UTF8, 0, text.data(), static_cast<int>(text.size()), result.data(),
        static_cast<int>(result.size()), nullptr, nullptr);
    result.resize(size);
    return result;
}

std::wstring textOf(HWND field) {
    std::wstring text(static_cast<size_t>(GetWindowTextLengthW(field)) + 1, 0);
    text.resize(GetWindowTextW(field, text.data(), static_cast<int>(text.size())));
    std::wstring result;
    for (const WCHAR c : text)
        if (c != L'\r') result += c;
    return result;
}

struct Case {
    const char* keys;
    const WCHAR* expected;
    // Before the caret when the typing starts.
    const WCHAR* before = L"";
    // Only a field that tells its text can take a mark onto a word already there (D20).
    bool needsText = false;
};

const Case kCases[] = {
    {"tooi yeeu tieengs Vieetj.", L"tôi yêu tiếng Việt."},
    {"chaof windows, car nhaf!", L"chào windows, cả nhà!"},
    {"ddaay laf 2026 ddoongf ", L"đây là 2026 đồng "},
    {"DDAATS NUWOWCS ", L"ĐẤT NƯỚC "},
    {"vieetj<<eetj ", L"việt "},
    {"hoaf<f ", L"hò "},
    {"tooi\nddi ", L"tôi\nđi "},
    {"nguowif~", L"người"},
    {"nguowif~,", L"ngườ,i"},
    {"1 [a] {} (b) 50%? \"c\"", L"1 [a] {} (b) 50%? \"c\""},
    {"j ", L"học ", L"hoc", true},
    {"bar ", L"foobar ", L"foo", true},
    // Back into a word that just ended (D20).
    {"their <<<ir ", L"their ", L"", true},
    {"nhaamff <<f ", L"nhầm ", L"", true},
    {"ddungsg\n<<<s ", L"đúng ", L"", true},
    {"are <<<r<re ", L"are ", L"", true},
    {"are <<<r<\n", L"a\n", L"", true},
};

const Case kVNICases[] = {
    {"to6i ye6u tie6ng1 Vie6t5.", L"tôi yêu tiếng Việt."},
    {"nam8 2026 ", L"năm 2026 "},
    {"5 ", L"học ", L"hoc", true},
};

int failures = 0;

void report(const std::string& place, const char* keys, const std::wstring& text,
            const std::wstring& expected) {
    const bool isRight = text == expected;
    if (!isRight) ++failures;
    printf(
        "%s %s: %s -> \"%s\"%s%s\n", isRight ? "ok  " : "FAIL", place.c_str(), keys,
        utf8(text).c_str(), isRight ? "" : ", not ", isRight ? "" : utf8(expected).c_str());
}

template <size_t count>
void run(const Case (&cases)[count], const WCHAR* fieldClass, HWND window, bool tellsText,
         DWORD gap) {
    for (const Case& one : cases) {
        if (one.needsText && !tellsText) continue;
        HWND field = CreateWindowExW(
            0, fieldClass, L"", WS_CHILD | WS_VISIBLE | ES_MULTILINE, 0, 0, 600, 200,
            window, nullptr, module, nullptr);
        if (!field) {
            printf("FAIL no field %ls\n", fieldClass);
            ++failures;
            return;
        }
        if (tellsText) SendMessageW(field, EM_SETEDITSTYLE, SES_USECTF, SES_USECTF);
        SetFocus(field);
        pump(100);
        SetWindowTextW(field, one.before);
        const int length = lstrlenW(one.before);
        SendMessageW(field, EM_SETSEL, length, length);
        pump(50);
        type(one.keys, gap);
        report(
            utf8(fieldClass) + ", a key every " + std::to_string(gap) + " ms", one.keys,
            textOf(field), one.expected);
        DestroyWindow(field);
        pump(30);
    }
}

HWND makeField(HWND window, const WCHAR* fieldClass, DWORD style) {
    HWND field = CreateWindowExW(
        0, fieldClass, L"", WS_CHILD | WS_VISIBLE | style, 0, 0, 600, 200, window, nullptr, module,
        nullptr);
    if (lstrcmpW(fieldClass, L"EDIT") != 0)
        SendMessageW(field, EM_SETEDITSTYLE, SES_USECTF, SES_USECTF);
    SetFocus(field);
    pump(100);
    return field;
}

// A password goes in as typed, digits too.
void password(HWND window) {
    for (const WCHAR* fieldClass : {L"EDIT", MSFTEDIT_CLASS}) {
        HWND edit = makeField(window, fieldClass, ES_PASSWORD);
        type("tooi2026@", 30);
        report(utf8(fieldClass) + ", password", "tooi2026@", textOf(edit), L"tooi2026@");
        DestroyWindow(edit);
        pump(30);
    }
}

// A click at the start of the text: the next keys go there, and nothing of the last word with them.
void click(HWND window, const WCHAR* fieldClass, const char* before, const char* after,
           const WCHAR* expected) {
    HWND edit = makeField(window, fieldClass, ES_MULTILINE);
    type(before, 30);
    POINT place = {2, 8};
    ClientToScreen(edit, &place);
    SetCursorPos(place.x, place.y);
    INPUT inputs[2] = {};
    inputs[0].type = inputs[1].type = INPUT_MOUSE;
    inputs[0].mi.dwFlags = MOUSEEVENTF_LEFTDOWN;
    inputs[1].mi.dwFlags = MOUSEEVENTF_LEFTUP;
    SendInput(2, inputs, sizeof(INPUT));
    pump(300);
    type(after, 30);
    report(utf8(fieldClass) + ", " + before + ", a click at the start", after, textOf(edit), expected);
    DestroyWindow(edit);
    pump(30);
}

// MARK: - Other apps

struct Search {
    const WCHAR* className;
    const WCHAR* title;
    HWND found = nullptr;
};

HWND waitForWindow(const WCHAR* className, const WCHAR* title) {
    Search search{className, title};
    for (int attempt = 0; attempt < 300 && !search.found; ++attempt) {
        EnumWindows(
            [](HWND window, LPARAM info) -> BOOL {
                auto& search = *reinterpret_cast<Search*>(info);
                WCHAR name[256] = L"", title[256] = L"";
                GetClassNameW(window, name, 256);
                GetWindowTextW(window, title, 256);
                if (!IsWindowVisible(window) || wcscmp(name, search.className) != 0 ||
                    !wcsstr(title, search.title))
                    return TRUE;
                search.found = window;
                return FALSE;
            },
            reinterpret_cast<LPARAM>(&search));
        if (!search.found) pump(100);
    }
    return search.found;
}

bool bringToFront(HWND window) {
    for (int attempt = 0; attempt < 20 && GetForegroundWindow() != window; ++attempt) {
        // Windows lets only the program with the last key press choose the window in front.
        send(VK_F15, false);
        SetForegroundWindow(window);
        pump(200);
    }
    return GetForegroundWindow() == window;
}

PROCESS_INFORMATION start(std::wstring command) {
    STARTUPINFOW look = {sizeof look};
    PROCESS_INFORMATION process = {};
    CreateProcessW(
        nullptr, command.data(), nullptr, nullptr, FALSE, 0, nullptr, nullptr, &look, &process);
    return process;
}

const char kSentence[] = "tooi yeeu tieengs Vieetj, chaof windows 2026.";
const WCHAR kRead[] = L"tôi yêu tiếng Việt, chào windows 2026.";

void notepad() {
    const PROCESS_INFORMATION process = start(L"notepad.exe");
    HWND window = waitForWindow(L"Notepad", L"");
    HWND field = window ? FindWindowExW(window, nullptr, L"Edit", nullptr) : nullptr;
    if (!field || !bringToFront(window)) {
        printf("FAIL Notepad did not open\n");
        ++failures;
        return;
    }
    pump(1000);
    type(kSentence, 40);
    const int length = static_cast<int>(SendMessageW(field, WM_GETTEXTLENGTH, 0, 0));
    std::wstring text(static_cast<size_t>(length) + 1, 0);
    text.resize(SendMessageW(field, WM_GETTEXT, text.size(), reinterpret_cast<LPARAM>(text.data())));
    report("Notepad", kSentence, text, kRead);
    TerminateProcess(process.hProcess, 0);
}

const WCHAR kKept[] = L"của người dùng";
const WCHAR kAnswer[] = L"Tôi xem tệp rồi";

void setClipboard(const std::wstring& text) {
    if (!OpenClipboard(nullptr)) return;
    EmptyClipboard();
    const size_t size = (text.size() + 1) * sizeof(WCHAR);
    if (HGLOBAL memory = GlobalAlloc(GMEM_MOVEABLE, size)) {
        memcpy(GlobalLock(memory), text.c_str(), size);
        GlobalUnlock(memory);
        SetClipboardData(CF_UNICODETEXT, memory);
    }
    CloseClipboard();
}

std::wstring clipboard() {
    std::wstring text;
    if (!OpenClipboard(nullptr)) return text;
    if (HANDLE memory = GetClipboardData(CF_UNICODETEXT)) {
        text = static_cast<const WCHAR*>(GlobalLock(memory));
        GlobalUnlock(memory);
    }
    CloseClipboard();
    return text;
}

const WCHAR kAsked[] = L"Tôi sem file rồi";

// The panels of Lynk Key that do not take the keyboard: the bar and the button.
std::vector<HWND> panels() {
    std::vector<HWND> found;
    EnumWindows(
        [](HWND window, LPARAM info) -> BOOL {
            WCHAR title[64] = L"";
            GetWindowTextW(window, title, 64);
            if (IsWindowVisible(window) && wcscmp(title, L"Lynk Key") == 0 &&
                GetWindowLongW(window, GWL_EXSTYLE) & WS_EX_NOACTIVATE)
                reinterpret_cast<std::vector<HWND>*>(info)->push_back(window);
            return TRUE;
        },
        reinterpret_cast<LPARAM>(&found));
    return found;
}

bool hasPanel() { return !panels().empty(); }

// Presses a button of the bar as a screen reader does, in the English app.
bool press(const WCHAR* name) {
    ComPtr<IUIAutomation> automation;
    if (FAILED(CoCreateInstance(CLSID_CUIAutomation, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&automation))))
        return false;
    VARIANT value = {};
    value.vt = VT_BSTR;
    value.bstrVal = SysAllocString(name);
    ComPtr<IUIAutomationCondition> isNamed;
    automation->CreatePropertyCondition(UIA_NamePropertyId, value, &isNamed);
    VariantClear(&value);
    for (HWND panel : panels()) {
        ComPtr<IUIAutomationElement> all, button;
        ComPtr<IUIAutomationInvokePattern> action;
        if (SUCCEEDED(automation->ElementFromHandle(panel, &all)) &&
            SUCCEEDED(all->FindFirst(TreeScope_Descendants, isNamed.Get(), &button)) && button &&
            SUCCEEDED(button->GetCurrentPatternAs(UIA_InvokePatternId, IID_PPV_ARGS(&action))) && action)
            return SUCCEEDED(action->Invoke());
    }
    return false;
}

// What is on the screen, for a wrong result.
void listWindows() {
    printf("In front: %p\n", static_cast<void*>(GetForegroundWindow()));
    EnumWindows(
        [](HWND window, LPARAM) -> BOOL {
            WCHAR name[128] = L"", title[128] = L"";
            GetClassNameW(window, name, 128);
            GetWindowTextW(window, title, 128);
            RECT place = {};
            GetWindowRect(window, &place);
            if (IsWindowVisible(window))
                printf("  %p %s \"%s\" %ld,%ld %ld,%ld\n", static_cast<void*>(window), utf8(name).c_str(),
                       utf8(title).c_str(), place.left, place.top, place.right, place.bottom);
            return TRUE;
        },
        0);
}

// The exit status of the installed app.
DWORD run(const WCHAR* option) {
    WCHAR programs[MAX_PATH];
    GetEnvironmentVariableW(L"ProgramFiles", programs, MAX_PATH);
    const PROCESS_INFORMATION app =
        start(L"\"" + std::wstring(programs) + L"\\Lynk Key\\LynkKey.exe\" " + option);
    DWORD status = 99;
    WaitForSingleObject(app.hProcess, 20000);
    GetExitCodeProcess(app.hProcess, &status);
    return status;
}

void help() {
    const PROCESS_INFORMATION process = start(L"notepad.exe");
    HWND window = waitForWindow(L"Notepad", L"");
    HWND field = window ? FindWindowExW(window, nullptr, L"Edit", nullptr) : nullptr;
    if (!field || !bringToFront(window)) {
        printf("FAIL Notepad did not open\n");
        ++failures;
        return;
    }
    setClipboard(kKept);
    SendMessageW(field, WM_SETTEXT, 0, reinterpret_cast<LPARAM>(kAsked));
    SendMessageW(field, EM_SETSEL, 0, -1);
    INPUT inputs[6] = {};
    const WORD keys[] = {VK_CONTROL, VK_SHIFT, 'R', 'R', VK_SHIFT, VK_CONTROL};
    for (int i = 0; i < 6; ++i) {
        inputs[i].type = INPUT_KEYBOARD;
        inputs[i].ki.wVk = keys[i];
        inputs[i].ki.dwFlags = i < 3 ? 0 : KEYEVENTF_KEYUP;
    }
    SendInput(6, inputs, sizeof(INPUT));
    for (int i = 0; i < 100 && GetForegroundWindow() == window; ++i) pump(100);
    pump(1500);
    WCHAR title[64] = L"";
    GetWindowTextW(GetForegroundWindow(), title, 64);
    report("Window in front", "Ctrl+Shift+R", title, L"Lynk Key");
    const auto text = [field] {
        std::wstring text(64, 0);
        text.resize(
            SendMessageW(field, WM_GETTEXT, 64, reinterpret_cast<LPARAM>(text.data())));
        return text;
    };
    // The request; the answer then takes the place of the text.
    type("abc\n", 40);
    pump(4000);
    report("Notepad", "the answer in place of the selection", text(), kAnswer);
    report("Clipboard", "as before", clipboard(), kKept);
    report("Bar", "Undo is there", press(L"Undo") ? L"yes" : L"no", L"yes");
    pump(1500);
    report("Notepad", "Undo", text(), kAsked);
    report("Bar", "Redo is there", press(L"Redo") ? L"yes" : L"no", L"yes");
    pump(3000);
    report("Notepad", "Redo", text(), kAnswer);

    // The bar goes when the user types; a double click on a word shows the button.
    SendMessageW(field, EM_SETSEL, 0, 0);
    type("x", 40);
    pump(1500);
    report("Bar", "gone after a key", hasPanel() ? L"no" : L"yes", L"yes");
    const LRESULT word = SendMessageW(field, EM_POSFROMCHAR, 3, 0);
    POINT place = {GET_X_LPARAM(word) + 4, GET_Y_LPARAM(word) + 6};
    ClientToScreen(field, &place);
    SetCursorPos(place.x, place.y);
    INPUT clicks[4] = {};
    for (int i = 0; i < 4; ++i) {
        clicks[i].type = INPUT_MOUSE;
        clicks[i].mi.dwFlags = i % 2 ? MOUSEEVENTF_LEFTUP : MOUSEEVENTF_LEFTDOWN;
    }
    // The window of this test is always on top, and lies over the text.
    ShowWindow(FindWindowW(L"LynkKeyTypingTest", nullptr), SW_HIDE);
    bringToFront(window);
    pump(300);
    WCHAR under[64] = L"";
    GetClassNameW(WindowFromPoint(place), under, 64);
    report("Pointer", "over the text", under, L"Edit");
    SendInput(4, clicks, sizeof(INPUT));
    pump(2500);
    DWORD from = 0, to = 0;
    SendMessageW(field, EM_GETSEL, reinterpret_cast<WPARAM>(&from), reinterpret_cast<LPARAM>(&to));
    report("Notepad", "a word is selected", to > from ? L"yes" : L"no", L"yes");
    if (!hasPanel() || GetForegroundWindow() != window) listWindows();
    report("Button", "beside a word selected with the mouse", hasPanel() ? L"yes" : L"no", L"yes");
    report("App", "told of the selection", std::to_wstring(run(L"--selected")), L"0");
    report("Notepad", "still in front", GetForegroundWindow() == window ? L"yes" : L"no", L"yes");
    TerminateProcess(process.hProcess, 0);
}

// The window of the underlines, which clicks go through.
HWND underlines() {
    for (HWND panel : panels())
        if (GetWindowLongW(panel, GWL_EXSTYLE) & WS_EX_TRANSPARENT) return panel;
    return nullptr;
}

// Only told: Lynk Key works with any of them missing.
void listDictionaries() {
    ComPtr<ISpellCheckerFactory> factory;
    const HRESULT result = CoCreateInstance(
        __uuidof(SpellCheckerFactory), nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory));
    if (FAILED(result)) printf("No spelling of Windows: 0x%08lX\n", static_cast<unsigned long>(result));
    for (const WCHAR* language : {L"vi-VN", L"en-US"}) {
        BOOL isThere = FALSE;
        if (factory) factory->IsSupported(language, &isThere);
        printf("Windows has a dictionary for %s: %s\n", utf8(language).c_str(), isThere ? "yes" : "no");
    }
}

// Wrong whatever dictionaries Windows has, as the word list of Lynk Key knows it.
const WCHAR kWrong[] = L"Tôi gữi chị tệp rồi";
const WCHAR kRight[] = L"Tôi gửi chị tệp rồi ";

void mistakes() {
    listDictionaries();
    const PROCESS_INFORMATION process = start(L"notepad.exe");
    HWND window = waitForWindow(L"Notepad", L"");
    HWND field = window ? FindWindowExW(window, nullptr, L"Edit", nullptr) : nullptr;
    if (!field || !bringToFront(window)) {
        printf("FAIL Notepad did not open\n");
        ++failures;
        return;
    }
    // The window of this test is always on top, and lies over the text.
    ShowWindow(FindWindowW(L"LynkKeyTypingTest", nullptr), SW_HIDE);
    bringToFront(window);
    setClipboard(kKept);
    SendMessageW(field, WM_SETTEXT, 0, reinterpret_cast<LPARAM>(kWrong));
    const int end = lstrlenW(kWrong);
    SendMessageW(field, EM_SETSEL, end, end);
    pump(500);
    // Only after a key is the text looked at.
    type(" ", 40);
    // The word list is read at the first look.
    for (int i = 0; i < 100 && !underlines(); ++i) pump(100);
    const LRESULT word = SendMessageW(field, EM_POSFROMCHAR, 5, 0);
    POINT place = {GET_X_LPARAM(word) + 2, GET_Y_LPARAM(word) + 8};
    ClientToScreen(field, &place);
    HWND lines = underlines();
    RECT all = {};
    if (lines) GetWindowRect(lines, &all);
    report("Underline", "under the wrong word", PtInRect(&all, place) ? L"yes" : L"no", L"yes");
    if (!lines) listWindows();
    SetCursorPos(place.x, place.y);
    INPUT clicks[2] = {};
    clicks[0].type = clicks[1].type = INPUT_MOUSE;
    clicks[0].mi.dwFlags = MOUSEEVENTF_LEFTDOWN;
    clicks[1].mi.dwFlags = MOUSEEVENTF_LEFTUP;
    SendInput(2, clicks, sizeof(INPUT));
    pump(1500);
    DWORD from = 0, to = 0;
    SendMessageW(field, EM_GETSEL, reinterpret_cast<WPARAM>(&from), reinterpret_cast<LPARAM>(&to));
    report("Notepad", "gets the click", from == to && from > 3 && from < 8 ? L"yes" : L"no", L"yes");
    const bool isPressed = press(L"gửi");
    if (!isPressed) listWindows();
    report("Panel", "has the right word", isPressed ? L"yes" : L"no", L"yes");
    pump(2500);
    std::wstring text(64, 0);
    text.resize(SendMessageW(field, WM_GETTEXT, 64, reinterpret_cast<LPARAM>(text.data())));
    report("Notepad", "the right word", text, kRight);
    SendMessageW(field, EM_GETSEL, reinterpret_cast<WPARAM>(&from), reinterpret_cast<LPARAM>(&to));
    report("Caret", "back where it was", std::to_wstring(from), std::to_wstring(lstrlenW(kRight)));
    report("Clipboard", "as before", clipboard(), kKept);
    report("Underline", "gone", hasPanel() ? L"no" : L"yes", L"yes");
    if (hasPanel()) listWindows();
    TerminateProcess(process.hProcess, 0);
}

// The page puts what it has in its title, which is the window's.
void edge() {
    WCHAR folder[MAX_PATH];
    GetTempPathW(MAX_PATH, folder);
    const std::wstring page = std::wstring(folder) + L"lynkkey-typing.html";
    FILE* file = nullptr;
    if (_wfopen_s(&file, page.c_str(), L"wb") != 0 || !file) return;
    fputs(
        "<!doctype html><meta charset=utf-8><title>LK:</title><body "
        "oninput=\"document.title='LK:'+t.value.replace(/\\n/g,'/')+'|'+p.value\"><textarea id=t autofocus rows=5 "
        "cols=60></textarea><input id=p type=password>",
        file);
    fclose(file);
    WCHAR programs[MAX_PATH];
    GetEnvironmentVariableW(L"ProgramFiles(x86)", programs, MAX_PATH);
    const PROCESS_INFORMATION process = start(
        L"\"" + std::wstring(programs) + L"\\Microsoft\\Edge\\Application\\msedge.exe\" --app=\"" +
        page + L"\" --no-first-run --user-data-dir=\"" + folder + L"lynkkey-edge\"");
    HWND window = waitForWindow(L"Chrome_WidgetWin_1", L"LK:");
    if (!window || !bringToFront(window)) {
        printf("FAIL Edge did not open\n");
        ++failures;
        return;
    }
    pump(2000);
    type(kSentence, 40);
    pump(500);
    std::wstring text = textOf(window);
    if (text.rfind(L"LK:", 0) == 0) text = text.substr(3);
    report("Edge", kSentence, text, std::wstring(kRead) + L"|");
    // Back into words, and Return right after one.
    const char again[] = "\nhoc <j their <<<ir are <<<r<re nhaamff <<f \ntooi\nx ";
    type(again, 40);
    pump(500);
    text = textOf(window);
    report("Edge", again, text.substr(text.find(L'/') + 1),
           L"học their are nhầm /tôi/x |");
    type("\ttooi2026@", 40);
    pump(500);
    text = textOf(window);
    const size_t bar = text.find(L'|');
    report("Edge, password", "tooi2026@", bar == std::wstring::npos ? L"" : text.substr(bar + 1),
           L"tooi2026@");
    TerminateProcess(process.hProcess, 0);
}

}  // namespace

int main(int count, char** arguments) {
    const std::string mode = count > 1 ? arguments[1] : "";
    SetConsoleOutputCP(CP_UTF8);
    module = GetModuleHandleW(nullptr);
    if (FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) return 2;
    LoadLibraryW(L"Msftedit.dll");

    WNDCLASSW look = {};
    look.lpfnWndProc = DefWindowProcW;
    look.hInstance = module;
    look.lpszClassName = L"LynkKeyTypingTest";
    RegisterClassW(&look);
    HWND window = CreateWindowExW(
        WS_EX_TOPMOST, look.lpszClassName, L"Lynk Key", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 40, 40,
        640, 260, nullptr, nullptr, module, nullptr);
    if (!bringToFront(window)) {
        printf("The window cannot come to the front, so no key would reach it\n");
        return 2;
    }

    if (mode == "help" || mode == "mistakes") {
        mode == "help" ? help() : mistakes();
        printf("%d wrong\n", failures);
        return failures ? 1 : 0;
    }

    ITfThreadMgr* manager = nullptr;
    TfClientId client = 0;
    ITfInputProcessorProfileMgr* profiles = nullptr;
    HRESULT result = CoCreateInstance(
        CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgr,
        reinterpret_cast<void**>(&manager));
    if (SUCCEEDED(result)) result = manager->Activate(&client);
    if (SUCCEEDED(result))
        result = CoCreateInstance(
            CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
            IID_ITfInputProcessorProfileMgr, reinterpret_cast<void**>(&profiles));
    if (SUCCEEDED(result))
        result = profiles->ActivateProfile(
            TF_PROFILETYPE_INPUTPROCESSOR, kLanguage, kTextServiceClass, kProfile, nullptr,
            (mode == "apps" ? TF_IPPMF_FORSESSION : TF_IPPMF_FORPROCESS) |
                TF_IPPMF_ENABLEPROFILE | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE);
    if (FAILED(result)) {
        printf("FAIL the text service is not on: 0x%08lX\n", static_cast<unsigned long>(result));
        return 1;
    }
    pump(300);
    printf(
        "text service loaded: %s; its core: %s; layout %p\n",
        GetModuleHandleW(L"LynkKeyTextService.dll") ? "yes" : "no",
        GetModuleHandleW(L"LynkKeyTyping.dll") ? "yes" : "no",
        static_cast<void*>(GetKeyboardLayout(0)));

    if (mode == "apps") {
        notepad();
        edge();
    }
    if (mode.empty()) {
        password(window);
        // The order of a click and the word is a matter of time.
        for (int i = 0; i < 10; ++i) click(window, L"EDIT", "xin tooi", "ddi ", L"đi xin tôi");
        click(window, L"EDIT", "xin tooi", "\n", L"\nxin tôi");
        click(window, MSFTEDIT_CLASS, "xin tooi", "ddi ", L"đi xin tôi");
        click(window, MSFTEDIT_CLASS, "xin tooi", "\n", L"\nxin tôi");
        click(window, MSFTEDIT_CLASS, "xin are <<<r<", "t ", L"t xin ");
    }
    for (const DWORD gap : {60u, 5u, 0u}) {
        if (mode == "apps") break;
        if (mode == "vni") {
            run(kVNICases, MSFTEDIT_CLASS, window, true, gap);
            run(kVNICases, L"EDIT", window, false, gap);
        } else {
            run(kCases, MSFTEDIT_CLASS, window, true, gap);
            run(kCases, L"EDIT", window, false, gap);
        }
    }
    printf("%d wrong\n", failures);
    fflush(stdout);
    profiles->Release();
    manager->Deactivate();
    manager->Release();
    return failures ? 1 : 0;
}
