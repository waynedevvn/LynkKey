// The functions of LynkKeyTyping.dll (Packages/LynkKeyWindowsCore, Sources/LynkKeyTyping).
#pragma once
#include <windows.h>

struct Edit {
    // Filled by the core, in this order: consumed, taken, hasText, ends, length.
    INT32 numbers[5] = {};
    WCHAR text[128] = {};

    bool consumed() const { return numbers[0] != 0; }
    LONG taken() const { return numbers[1]; }
    bool hasText() const { return numbers[2] != 0; }
    bool ends() const { return numbers[3] != 0; }
    LONG length() const { return numbers[4]; }
};

// The word being typed on one thread. Without the core every key goes to the app as it is.
class Typing {
public:
    Typing();
    ~Typing();
    Typing(const Typing&) = delete;
    Typing& operator=(const Typing&) = delete;

    bool ready() const { return composer_ != nullptr; }
    void setOptions(UINT32 options);
    bool wants(UINT32 key);
    // Whether Return or Tab changes the app's text first.
    bool wantsEnd();
    void type(UINT32 key, const WCHAR* before, INT32 length, Edit& edit);
    void backspace(Edit& edit);
    void endWord(Edit& edit);
    void leave(Edit& edit);

private:
    void* composer_ = nullptr;
};
