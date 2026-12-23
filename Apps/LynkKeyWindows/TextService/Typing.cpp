#include "Typing.h"

#include "Globals.h"

namespace {

struct Core {
    void*(__cdecl* create)(UINT32) = nullptr;
    void(__cdecl* destroy)(void*) = nullptr;
    void(__cdecl* setOptions)(void*, UINT32) = nullptr;
    INT32(__cdecl* wants)(void*, UINT32) = nullptr;
    INT32(__cdecl* wantsEnd)(void*) = nullptr;
    void(__cdecl* type)(void*, UINT32, const WCHAR*, INT32, INT32*, WCHAR*) = nullptr;
    void(__cdecl* backspace)(void*, INT32*, WCHAR*) = nullptr;
    void(__cdecl* endWord)(void*, INT32*, WCHAR*) = nullptr;
    void(__cdecl* leave)(void*, INT32*, WCHAR*) = nullptr;
    bool ready = false;

    Core() {
        // By its full path, with the libraries beside it: this code runs in other apps, whose
        // folder and search path are theirs.
        WCHAR path[MAX_PATH];
        if (!pathBesideModule(L"LynkKeyTyping.dll", path)) return;
        HMODULE library = LoadLibraryExW(
            path, nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
        if (!library) return;
        ready = find(library, "lk_create", create) && find(library, "lk_destroy", destroy) &&
                find(library, "lk_set_options", setOptions) && find(library, "lk_wants", wants) &&
                find(library, "lk_wants_end", wantsEnd) &&
                find(library, "lk_type", type) && find(library, "lk_backspace", backspace) &&
                find(library, "lk_end_word", endWord) && find(library, "lk_leave", leave);
    }

    template <typename Function>
    static bool find(HMODULE library, const char* name, Function& function) {
        function = reinterpret_cast<Function>(
            reinterpret_cast<void*>(GetProcAddress(library, name)));
        return function != nullptr;
    }
};

const Core& core() {
    static const Core loaded;
    return loaded;
}

}  // namespace

Typing::Typing() {
    if (core().ready) composer_ = core().create(0);
}

Typing::~Typing() {
    if (composer_) core().destroy(composer_);
}

void Typing::setOptions(UINT32 options) {
    if (composer_) core().setOptions(composer_, options);
}

bool Typing::wants(UINT32 key) { return composer_ && core().wants(composer_, key) != 0; }

bool Typing::wantsEnd() { return composer_ && core().wantsEnd(composer_) != 0; }

void Typing::type(UINT32 key, const WCHAR* before, INT32 length, Edit& edit) {
    if (composer_) core().type(composer_, key, before, length, edit.numbers, edit.text);
}

void Typing::backspace(Edit& edit) {
    if (composer_) core().backspace(composer_, edit.numbers, edit.text);
}

void Typing::endWord(Edit& edit) {
    if (composer_) core().endWord(composer_, edit.numbers, edit.text);
}

void Typing::leave(Edit& edit) {
    if (composer_) core().leave(composer_, edit.numbers, edit.text);
}
