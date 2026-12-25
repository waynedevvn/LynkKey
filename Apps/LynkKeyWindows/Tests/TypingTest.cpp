// Types with the registered text service, as a person would, and reads the text back.
// Usage: TypingTest.exe [vni | apps | browsers | help | area | mistakes | hints | chat]
//   (none)  the fields of Windows, in this program, with the default settings
//   vni     the same fields, after the settings say VNI
//   apps    Notepad and Edge
//   browsers  Edge, Chrome and Firefox: no line under the word that is typed; and the browser that
//           check.ps1 opened before Lynk Key was there
//   help    Ctrl+Shift+R on text selected in Notepad, with the settings app running and a service
//           that answers every request with kAnswer
//   area    Ctrl+Shift+S over a text in Notepad, with the same app and service
//   hints   the next words in Notepad, which the settings let the service of check.ps1 read
//   chat    other ways to say a message in this program, run as zalo.exe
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
        const bool isArrow = code >= VK_LEFT && code <= VK_DOWN;
        input.ki.dwFlags = flags | (isArrow ? KEYEVENTF_EXTENDEDKEY : 0);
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
    // Marks kept or given back at the word end (D4).
    {"vuwn aj, lieetjk ddungsg<< ", L"vưn ạ, liệtk đún "},
    {"was here, danhsach ISO27001 ", L"was here, danhsach ISO27001 "},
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
    {"hopsg\n<<<s ", L"hóp ", L"", true},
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
        if (attempt >= 5 && GetForegroundWindow() != window) {
            // Windows may refuse that for good; a click it never refuses.
            RECT place = {};
            GetWindowRect(window, &place);
            SetWindowPos(window, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            SetCursorPos((place.left + place.right) / 2, (place.top + place.bottom) / 2);
            INPUT clicks[2] = {};
            clicks[0].type = clicks[1].type = INPUT_MOUSE;
            clicks[0].mi.dwFlags = MOUSEEVENTF_LEFTDOWN;
            clicks[1].mi.dwFlags = MOUSEEVENTF_LEFTUP;
            SendInput(2, clicks, sizeof(INPUT));
        }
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
    // What the icon by the clock is to show.
    WCHAR programs[MAX_PATH];
    GetEnvironmentVariableW(L"ProgramFiles", programs, MAX_PATH);
    const PROCESS_INFORMATION asked = start(L"\"" + std::wstring(programs) + L"\\Lynk Key\\LynkKey.exe\" --language");
    DWORD tongue = 99;
    if (asked.hProcess && WaitForSingleObject(asked.hProcess, 30000) == WAIT_OBJECT_0)
        GetExitCodeProcess(asked.hProcess, &tongue);
    report("Icon", "Vietnamese in Notepad", std::to_wstring(tongue), L"0");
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
    // The app may be asking this program meanwhile.
    for (int i = 0; i < 300 && WaitForSingleObject(app.hProcess, 0) == WAIT_TIMEOUT; ++i) pump(60);
    GetExitCodeProcess(app.hProcess, &status);
    return status;
}

// Ctrl+Shift with `key`.
void pressShortcut(WORD key) {
    INPUT inputs[6] = {};
    const WORD keys[] = {VK_CONTROL, VK_SHIFT, key, key, VK_SHIFT, VK_CONTROL};
    for (int i = 0; i < 6; ++i) {
        inputs[i].type = INPUT_KEYBOARD;
        inputs[i].ki.wVk = keys[i];
        inputs[i].ki.dwFlags = i < 3 ? 0 : KEYEVENTF_KEYUP;
    }
    SendInput(6, inputs, sizeof(INPUT));
}

void sendMouse(DWORD flags) {
    INPUT input = {};
    input.type = INPUT_MOUSE;
    input.mi.dwFlags = flags;
    SendInput(1, &input, sizeof(INPUT));
}

// A window of Lynk Key is in front, as large as the screen or not.
bool isInFront(bool isScreen) {
    HWND front = GetForegroundWindow();
    WCHAR title[64] = L"";
    RECT place = {};
    GetWindowTextW(front, title, 64);
    GetWindowRect(front, &place);
    const bool isAll = place.right - place.left == GetSystemMetrics(SM_CXSCREEN) &&
                       place.bottom - place.top == GetSystemMetrics(SM_CYSCREEN);
    return wcscmp(title, L"Lynk Key") == 0 && isAll == isScreen;
}

bool waitForFront(bool isScreen) {
    for (int i = 0; i < 100; ++i) {
        if (isInFront(isScreen)) return true;
        pump(100);
    }
    listWindows();
    return false;
}

// Text in Notepad, an area drawn over it, and the panel that reads it.
void area() {
    ShowWindow(FindWindowW(L"LynkKeyTypingTest", nullptr), SW_HIDE);
    const PROCESS_INFORMATION process = start(L"notepad.exe");
    HWND window = waitForWindow(L"Notepad", L"");
    HWND field = window ? FindWindowExW(window, nullptr, L"Edit", nullptr) : nullptr;
    if (!field || !bringToFront(window)) {
        printf("FAIL Notepad did not open\n");
        ++failures;
        return;
    }
    SendMessageW(field, WM_SETTEXT, 0, reinterpret_cast<LPARAM>(L"The ferry leaves the harbour at noon\r\n\r\n\r\n\r\n\r\n\r\n"));
    // The caret below the area, so that only the text is in the picture.
    SendMessageW(field, EM_SETSEL, 1000, 1000);
    pump(500);
    POINT from = {0, 0}, to = {420, 60};
    ClientToScreen(field, &from);
    ClientToScreen(field, &to);

    pressShortcut('S');
    report("Screen", "Ctrl+Shift+S covers it", waitForFront(true) ? L"yes" : L"no", L"yes");
    pump(500);
    send(VK_ESCAPE, false);
    pump(1000);
    report("Screen", "Esc gives it back", isInFront(true) ? L"no" : L"yes", L"yes");
    bringToFront(window);
    // What is over the text, for check.ps1 to show when it is read wrong.
    FILE* file = nullptr;
    if (_wfopen_s(&file, L"area.txt", L"w") == 0) {
        const HDC screen = GetDC(nullptr);
        for (int y = 0; y < 24; ++y) {
            for (int x = 0; x < 300; ++x) {
                const COLORREF color = GetPixel(screen, from.x + x, from.y + y);
                const int grey = (GetRValue(color) + GetGValue(color) + GetBValue(color)) / 3;
                fputc("0123456789abcde "[grey / 16], file);
            }
            fputc('\n', file);
        }
        ReleaseDC(nullptr, screen);
        fclose(file);
    }

    pressShortcut('S');
    report("Screen", "covered again", waitForFront(true) ? L"yes" : L"no", L"yes");
    pump(500);
    SetCursorPos(from.x, from.y);
    pump(100);
    sendMouse(MOUSEEVENTF_LEFTDOWN);
    for (int step = 1; step <= 10; ++step) {
        SetCursorPos(from.x + (to.x - from.x) * step / 10, from.y + (to.y - from.y) * step / 10);
        pump(30);
    }
    sendMouse(MOUSEEVENTF_LEFTUP);
    report("Panel", "after an area is drawn", waitForFront(false) ? L"yes" : L"no", L"yes");
    pump(6000);
    TerminateProcess(process.hProcess, 0);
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
    pressShortcut('R');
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
    type(" ", 40);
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
    // As far apart as a hand's: the first click still ends the word being typed.
    for (INPUT& one : clicks) {
        SendInput(1, &one, sizeof(INPUT));
        pump(60);
    }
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

// MARK: - Hints while writing

std::wstring textIn(HWND field) {
    std::wstring text(static_cast<size_t>(SendMessageW(field, WM_GETTEXTLENGTH, 0, 0)) + 1, 0);
    text.resize(SendMessageW(field, WM_GETTEXT, text.size(), reinterpret_cast<LPARAM>(text.data())));
    return text;
}

// What the app sees of the field, for a wrong result.
void tellField() {
    printf("--field ended with %lu\n", run(L"--field"));
    WCHAR folder[MAX_PATH];
    GetTempPathW(MAX_PATH, folder);
    FILE* file = nullptr;
    if (_wfopen_s(&file, (std::wstring(folder) + L"field.txt").c_str(), L"rb") != 0 || !file) return;
    char text[1024];
    text[fread(text, 1, sizeof text - 1, file)] = 0;
    fclose(file);
    printf("%s\n", text);
}

void expectPanel(const char* when, bool isWanted) {
    for (int i = 0; i < (isWanted ? 80 : 25) && !hasPanel(); ++i) pump(100);
    const bool isThere = hasPanel();
    if (isThere != isWanted) {
        listWindows();
        tellField();
    }
    report("Hint", when, isThere ? L"yes" : L"no", isWanted ? L"yes" : L"no");
}

void expectNoPanelSoon(const char* when) {
    for (int i = 0; i < 20 && hasPanel(); ++i) pump(50);
    report("Hint", when, hasPanel() ? L"still there" : L"gone", L"gone");
}

// Whether plain Tab and Esc are nobody's, as before a hint.
void expectKeysFree(const char* when) {
    const struct {
        const char* name;
        UINT key;
    } keys[] = {
        {"Tab", VK_TAB}, {"Esc", VK_ESCAPE}, {"Return", VK_RETURN}, {"Up", VK_UP}, {"Down", VK_DOWN}};
    for (const auto& [name, key] : keys) {
        const bool isFree = RegisterHotKey(nullptr, 1, 0, key);
        if (isFree) UnregisterHotKey(nullptr, 1);
        report(name, when, isFree ? L"free" : L"taken", L"free");
    }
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
    // Another word is clicked, then the wrong one again.
    const LRESULT other = SendMessageW(field, EM_POSFROMCHAR, 13, 0);
    POINT elsewhere = {GET_X_LPARAM(other) + 2, GET_Y_LPARAM(other) + 8};
    ClientToScreen(field, &elsewhere);
    SetCursorPos(elsewhere.x, elsewhere.y);
    SendInput(2, clicks, sizeof(INPUT));
    pump(3000);
    lines = underlines();
    if (lines) GetWindowRect(lines, &all);
    report("Underline", "stays after a click on another word", lines && PtInRect(&all, place) ? L"yes" : L"no", L"yes");
    SetCursorPos(place.x, place.y);
    SendInput(2, clicks, sizeof(INPUT));
    pump(1500);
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

void hints() {
    const PROCESS_INFORMATION process = start(L"notepad.exe");
    HWND window = waitForWindow(L"Notepad", L"");
    HWND field = window ? FindWindowExW(window, nullptr, L"Edit", nullptr) : nullptr;
    ShowWindow(FindWindowW(L"LynkKeyTypingTest", nullptr), SW_HIDE);
    if (!field || !bringToFront(window)) {
        printf("FAIL Notepad did not open\n");
        ++failures;
        return;
    }
    pump(1000);
    type("vif trowif muwa ", 40);
    expectPanel("after a pause", true);
    report("Notepad", "still in front", GetForegroundWindow() == window ? L"yes" : L"no", L"yes");
    type("\t", 0);
    pump(1000);
    report("Notepad", "Tab takes the words", textIn(field), L"vì trời mưa tới mai");
    expectNoPanelSoon("after Tab");
    expectKeysFree("after Tab");
    type("\t", 0);
    report("Notepad", "Tab is Tab again", textIn(field), L"vì trời mưa tới mai\t");

    // The last word is open, and this kind of field does not tell of it.
    SendMessageW(field, WM_SETTEXT, 0, reinterpret_cast<LPARAM>(L""));
    type("hoom nay trowif", 40);
    expectPanel("while a word is open", false);
    type(" ", 0);
    expectPanel("once it ended", true);
    type("dd", 0);
    expectNoPanelSoon("after a key");
    expectKeysFree("after a key");
    type("ejp ", 40);
    expectPanel("after the next pause", true);
    send(VK_ESCAPE, false);
    pump(300);
    expectNoPanelSoon("after Esc");
    type("quas ", 40);
    expectPanel("after Esc, for the same message", false);
    report("Notepad", "nothing else was typed", textIn(field), L"hôm nay trời đẹp quá ");
    expectKeysFree("at the end");
    TerminateProcess(process.hProcess, 0);
}

// A chat: two messages above a field.
void chat(HWND window) {
    int top = 4;
    for (const WCHAR* message : {L"Mai 8 gio gap nhau nhe", L"Chi co may viec can ban"}) {
        CreateWindowExW(
            0, L"STATIC", message, WS_CHILD | WS_VISIBLE, 10, top, 300, 24, window, nullptr, module, nullptr);
        top += 30;
    }
    HWND field = CreateWindowExW(
        0, L"EDIT", L"", WS_CHILD | WS_VISIBLE | WS_BORDER | ES_MULTILINE, 10, 90, 580, 60, window, nullptr,
        module, nullptr);
    SetFocus(field);
    pump(300);
    type("mai em nghi ", 40);
    expectPanel("asks about a new chat app", true);
    const bool isAnswered = press(L"Turn On");
    report("Question", "Turn On is there", isAnswered ? L"yes" : L"no", L"yes");
    for (int i = 0; i < 80 && !press(L"Mai em nghỉ ạ"); ++i) pump(100);
    pump(1500);
    if (textOf(field) != L"Mai em nghỉ ạ") {
        listWindows();
        tellField();
    }
    report("Chat", "a click takes the second", textOf(field), L"Mai em nghỉ ạ");
    SetWindowTextW(field, L"");
    type("mai em nghi ha ", 40);
    expectPanel("versions of another message", true);
    type("\t", 0);
    pump(1500);
    report("Chat", "Tab takes the first", textOf(field), L"Mai em nghỉ nha chị");
    expectKeysFree("after Tab");
    SetWindowTextW(field, L"");
    type("mai em nghi he ", 40);
    expectPanel("versions of a third message", true);
    // Down twice stays on the last, as Up does on the first.
    for (const int key : {VK_DOWN, VK_DOWN, VK_UP, VK_DOWN}) {
        send(static_cast<WORD>(key), false);
        pump(400);
    }
    report("Chat", "stays while choosing", hasPanel() ? L"yes" : L"no", L"yes");
    type("\n", 0);
    pump(1500);
    report("Chat", "Down and Return take the second", textOf(field), L"Mai em nghỉ ạ");
    expectKeysFree("after Return");
    SetWindowTextW(field, L"");
    type("mai em nghi hen ", 40);
    expectPanel("versions of a fourth message", true);
    type("\n", 0);
    pump(500);
    report("Chat", "Return alone is the app's", textOf(field), L"mai em nghi hen \n");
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

// The longest dark line across the part with the word of what `window` shows: letters have none this long.
int longestLine(HWND window, const std::string& name) {
    RECT place = {};
    GetClientRect(window, &place);
    MapWindowPoints(window, nullptr, reinterpret_cast<POINT*>(&place), 2);
    const int width = place.right - place.left, height = place.bottom - place.top;
    BITMAPINFO info = {};
    info.bmiHeader = {sizeof(BITMAPINFOHEADER), width, -height, 1, 32, BI_RGB};
    HDC screen = GetDC(nullptr), copy = CreateCompatibleDC(screen);
    DWORD* pixels = nullptr;
    HBITMAP picture = CreateDIBSection(
        copy, &info, DIB_RGB_COLORS, reinterpret_cast<void**>(&pixels), nullptr, 0);
    int longest = 0;
    if (picture) {
        SelectObject(copy, picture);
        BitBlt(copy, 0, 0, width, height, screen, place.left, place.top, SRCCOPY | CAPTUREBLT);
        GdiFlush();
        // Where the word is; the messages of Windows come at the lower right.
        for (int y = height / 3; y < height * 2 / 3; ++y) {
            int run = 0;
            for (int x = 20; x < width / 2; ++x) {
                const DWORD pixel = pixels[y * width + x];
                const int light = GetRValue(pixel) + GetGValue(pixel) + GetBValue(pixel);
                run = light < 450 ? run + 1 : 0;
                if (run > longest) longest = run;
            }
        }
        // For a person to look at.
        CreateDirectoryW(L"browsers", nullptr);
        FILE* file = nullptr;
        if (fopen_s(&file, ("browsers\\" + name + ".bmp").c_str(), "wb") == 0 && file) {
            const DWORD size = static_cast<DWORD>(width * height * 4);
            BITMAPFILEHEADER head = {0x4D42, 0, 0, 0, sizeof(head) + sizeof(BITMAPINFOHEADER)};
            head.bfSize = head.bfOffBits + size;
            fwrite(&head, sizeof head, 1, file);
            fwrite(&info.bmiHeader, sizeof(BITMAPINFOHEADER), 1, file);
            fwrite(pixels, size, 1, file);
            fclose(file);
        }
        DeleteObject(picture);
    }
    DeleteDC(copy);
    ReleaseDC(nullptr, screen);
    return longest;
}

// The browser shows check.ps1's page, with one line of large letters and its text in the title.
void browser(const std::string& name, const std::wstring& command, const WCHAR* className, const WCHAR* title) {
    PROCESS_INFORMATION process = {};
    if (!command.empty()) {
        process = start(command);
        if (!process.hProcess) {
            printf("     %s is not on this machine\n", name.c_str());
            return;
        }
    }
    HWND window = waitForWindow(className, title);
    if (!window || !bringToFront(window)) {
        printf("FAIL %s did not open\n", name.c_str());
        ++failures;
        return;
    }
    pump(3000);
    const auto check = [&](const char* when) {
        // The caret blinks and is no line across; a slow machine paints late.
        pump(600);
        const int line = longestLine(window, name + ", " + when);
        report(name, when, line > 60 ? L"a line of " + std::to_wstring(line) : L"no line", L"no line");
    };
    check("empty");
    type("tooi", 60);
    check("first word open");
    type(" muwowif", 60);
    check("second word open");
    type(" nhaamf<", 60);
    check("Backspace");
    type(" ", 60);
    check("word ended");
    printf("     %s shows \"%s\"\n", name.c_str(), utf8(textOf(window)).c_str());
    PostMessageW(window, WM_CLOSE, 0, 0);
    pump(800);
    if (process.hProcess) TerminateProcess(process.hProcess, 0);
}

// Ctrl and `key`.
void sendWithControl(WORD key) {
    INPUT inputs[4] = {};
    const struct {
        WORD key;
        DWORD flags;
    } steps[] = {
        {VK_CONTROL, 0}, {key, 0}, {key, KEYEVENTF_KEYUP}, {VK_CONTROL, KEYEVENTF_KEYUP}};
    for (int i = 0; i < 4; ++i) {
        inputs[i].type = INPUT_KEYBOARD;
        inputs[i].ki.wVk = steps[i].key;
        inputs[i].ki.wScan = static_cast<WORD>(MapVirtualKeyW(steps[i].key, MAPVK_VK_TO_VSC));
        inputs[i].ki.dwFlags = steps[i].flags;
    }
    SendInput(4, inputs, sizeof(INPUT));
    pump(300);
}

// The address bar of a browser: the words come out right with what it adds, and no line is under them.
void addressBar(const std::string& name, const std::wstring& command) {
    const PROCESS_INFORMATION process = start(command);
    HWND window = process.hProcess ? waitForWindow(L"Chrome_WidgetWin_1", L"LK:") : nullptr;
    if (!window || !bringToFront(window)) {
        printf("FAIL %s did not open\n", name.c_str());
        ++failures;
        return;
    }
    pump(3000);
    // It completes addresses the user typed before.
    sendWithControl('L');
    type("dantri.com.vn\n", 60);
    pump(3000);
    const struct {
        const char* keys;
        const WCHAR* expected;
        // Between two keys; 0 for all of them at once.
        DWORD gap = 60;
    } cases[] = {
        {"tooi yeeu tieengs Vieetj", L"tôi yêu tiếng Việt"},
        {"nguwowif dduwowngf ", L"người đường "},
        {"hocj<<oj ", L"họ "},
        // The bar adds "tri.com.vn" after "dan", and the rest of it after fewer letters.
        {"dant", L"dant"},
        {"danf", L"dàn"},
        {"danfh ", L"dành "},
        {"daan toocj", L"dân tộc"},
        {"ddan", L"đan"},
        // Backspace takes away only what the bar added.
        {"dan<f", L"dàn"},
        {"hoc j", L"hoc j"},
        {"muwa<af", L"mừa"},
        {"google windows car nhaf ", L"google windows cả nhà "},
        {"dantri car nhaf nguwowif Vieetj ", L"dantri cả nhà người Việt ", 0},
        {"danf ddaan danhf ", L"dàn đân dành ", 20},
    };
    for (const auto& [keys, expected, gap] : cases) {
        sendWithControl('L');
        type("<", 60);
        type(keys, gap);
        pump(400);
        if (keys == cases[0].keys) longestLine(window, name);
        setClipboard(L"nothing copied");
        // What the bar added is selected: Delete takes it away.
        send(VK_DELETE, false);
        pump(200);
        sendWithControl('A');
        sendWithControl('C');
        report(name, keys, clipboard(), expected);
    }
    // The bar remembers what was typed there and completes it after each key.
    for (const DWORD gap : {60, 120, 30, 60, 120, 30, 60, 120, 30, 60, 120, 30}) {
        sendWithControl('L');
        type("<", 60);
        type("google car ", gap);
        pump(300);
        setClipboard(L"nothing copied");
        send(VK_DELETE, false);
        pump(150);
        sendWithControl('A');
        sendWithControl('C');
        report(name + ", typed before", "google car ", clipboard(), L"google cả ");
    }
    // Return takes what the bar added.
    sendWithControl('L');
    type("<", 60);
    type("dan", 60);
    pump(600);
    type("\n", 0);
    pump(4000);
    sendWithControl('L');
    sendWithControl('C');
    report(name, "dan and Return", clipboard().find(L"dantri.com.vn") != std::wstring::npos ? L"dantri.com.vn" : clipboard(),
           L"dantri.com.vn");
    PostMessageW(window, WM_CLOSE, 0, 0);
    pump(800);
    TerminateProcess(process.hProcess, 0);
}

void browsers() {
    ShowWindow(FindWindowW(L"LynkKeyTypingTest", nullptr), SW_HIDE);
    WCHAR folder[MAX_PATH], programs[MAX_PATH], programs86[MAX_PATH];
    GetTempPathW(MAX_PATH, folder);
    GetEnvironmentVariableW(L"ProgramFiles", programs, MAX_PATH);
    GetEnvironmentVariableW(L"ProgramFiles(x86)", programs86, MAX_PATH);
    const std::wstring page = L"\"" + std::wstring(folder) + L"lynkkey-page.html";
    const std::wstring chromium =
        L" --no-first-run --no-default-browser-check --user-data-dir=\"" + std::wstring(folder);
    const WCHAR* chromiumClass = L"Chrome_WidgetWin_1";
    browser("Edge from before", L"", chromiumClass, L"LK-before:");
    browser("Edge", L"\"" + std::wstring(programs86) + L"\\Microsoft\\Edge\\Application\\msedge.exe\" --app=" + page +
                L"\"" + chromium + L"lynkkey-edge-2\"", chromiumClass, L"LK:");
    browser("Chrome", L"\"" + std::wstring(programs) + L"\\Google\\Chrome\\Application\\chrome.exe\" --app=" + page +
                L"\"" + chromium + L"lynkkey-chrome\"", chromiumClass, L"LK:");
    browser("Firefox", L"\"" + std::wstring(programs) + L"\\Mozilla Firefox\\firefox.exe\" -no-remote -profile \"" +
                std::wstring(folder) + L"lynkkey-firefox\" " + page + L"\"", L"MozillaWindowClass", L"LK:");
    addressBar("Address bar of Edge", L"\"" + std::wstring(programs86) + L"\\Microsoft\\Edge\\Application\\msedge.exe\" " +
                page + L"\"" + chromium + L"lynkkey-edge-3\"");
    addressBar("Address bar of Chrome", L"\"" + std::wstring(programs) + L"\\Google\\Chrome\\Application\\chrome.exe\" " +
                page + L"\"" + chromium + L"lynkkey-chrome-2\"");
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

    if (mode == "help" || mode == "area" || mode == "mistakes" || mode == "chat") {
        if (mode == "help") help();
        else if (mode == "area") area();
        else if (mode == "mistakes") mistakes();
        else chat(window);
        printf("%d wrong\n", failures);
        return failures ? 1 : 0;
    }

    const bool isOutside = mode == "apps" || mode == "hints" || mode == "browsers";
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
            (isOutside ? TF_IPPMF_FORSESSION : TF_IPPMF_FORPROCESS) |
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
    if (mode == "hints") hints();
    if (mode == "browsers") browsers();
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
        if (isOutside) break;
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
