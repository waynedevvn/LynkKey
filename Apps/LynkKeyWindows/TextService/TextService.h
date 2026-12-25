// Lynk Key as a keyboard of Windows: a text service of the Text Services Framework (D1). It shows
// the word being typed as a composition, in the app's own text, and never sends Backspace.
#pragma once
#include <msctf.h>

#include <initializer_list>

#include "Typing.h"

class TextService final : public ITfTextInputProcessorEx,
                          public ITfKeyEventSink,
                          public ITfCompositionSink,
                          public ITfThreadMgrEventSink,
                          public ITfDisplayAttributeProvider {
public:
    TextService();

    // IUnknown
    STDMETHODIMP QueryInterface(REFIID id, void** object) override;
    STDMETHODIMP_(ULONG) AddRef() override;
    STDMETHODIMP_(ULONG) Release() override;

    // ITfTextInputProcessorEx
    STDMETHODIMP Activate(ITfThreadMgr* manager, TfClientId client) override;
    STDMETHODIMP ActivateEx(ITfThreadMgr* manager, TfClientId client, DWORD flags) override;
    STDMETHODIMP Deactivate() override;

    // ITfKeyEventSink
    STDMETHODIMP OnSetFocus(BOOL foreground) override;
    STDMETHODIMP OnTestKeyDown(ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) override;
    STDMETHODIMP OnKeyDown(ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) override;
    STDMETHODIMP OnTestKeyUp(ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) override;
    STDMETHODIMP OnKeyUp(ITfContext* context, WPARAM key, LPARAM info, BOOL* eaten) override;
    STDMETHODIMP OnPreservedKey(ITfContext* context, REFGUID key, BOOL* eaten) override;

    // ITfCompositionSink
    STDMETHODIMP OnCompositionTerminated(TfEditCookie cookie, ITfComposition* composition) override;

    // ITfThreadMgrEventSink
    STDMETHODIMP OnInitDocumentMgr(ITfDocumentMgr* document) override;
    STDMETHODIMP OnUninitDocumentMgr(ITfDocumentMgr* document) override;
    STDMETHODIMP OnSetFocus(ITfDocumentMgr* focused, ITfDocumentMgr* previous) override;
    STDMETHODIMP OnPushContext(ITfContext* context) override;
    STDMETHODIMP OnPopContext(ITfContext* context) override;

    // ITfDisplayAttributeProvider
    STDMETHODIMP EnumDisplayAttributeInfo(IEnumTfDisplayAttributeInfo** all) override;
    STDMETHODIMP GetDisplayAttributeInfo(REFGUID id, ITfDisplayAttributeInfo** info) override;

    // What one key asks for, carried out in an edit session.
    enum class Work { type, backspace, endWord, leave, checkCaret, settle };
    HRESULT edit(TfEditCookie cookie, ITfContext* context, Work work, UINT32 key, bool& consumed);

private:
    ~TextService();

    struct Key {
        Work work = Work::leave;
        UINT32 character = 0;
        // Nothing for Lynk Key to do, not even to end the word: Shift alone.
        bool isNothing = false;
        // The app would get another character for this key.
        bool isTranslated = false;
    };
    Key read(WPARAM key, LPARAM info) const;
    bool canType(ITfContext* context) const;
    void prepare(ITfContext* context, const Key& read);
    void passBy(const Key& read, WPARAM key);
    bool run(ITfContext* context, Work work, UINT32 key);
    void leaveWord();
    void afterWord(UINT message, WPARAM key, LPARAM info);
    void click(MSG& message);
    static LRESULT CALLBACK watchMessages(int code, WPARAM isRemoved, LPARAM info);
    static LRESULT CALLBACK relay(HWND window, UINT message, WPARAM key, LPARAM info);
    bool endBefore(ITfContext* context, Work work, WPARAM key, LPARAM info);
    bool isCaretAtEnd(TfEditCookie cookie, ITfContext* context);
    bool hasScope(TfEditCookie cookie, ITfContext* context, std::initializer_list<int> wanted);
    bool isPassword(TfEditCookie cookie, ITfContext* context);
    bool isAddress(TfEditCookie cookie, ITfContext* context);
    bool isWordOpen() const { return composition_ || plainIn_; }
    HRESULT applyPlainly(TfEditCookie cookie, ITfContext* context, const Edit& edit, WCHAR key);
    HRESULT settle(TfEditCookie cookie, ITfContext* context);
    void keepPlainWord(ITfContext* context, const Edit& edit);
    bool isPlainWordThere(TfEditCookie cookie, ITfContext* context, bool isErasing);
    void leavePlainWord();

    HRESULT insert(TfEditCookie cookie, ITfContext* context, UINT32 key);
    HRESULT apply(TfEditCookie cookie, ITfContext* context, const Edit& edit, WCHAR key);
    HRESULT begin(TfEditCookie cookie, ITfContext* context, LONG taken);
    LONG readBefore(TfEditCookie cookie, ITfContext* context, WCHAR* text, LONG room);
    void placeCaretAfter(TfEditCookie cookie, ITfContext* context, ITfRange* range);
    void endComposition(TfEditCookie cookie);
    void markWord(HWND field);

    LONG references_ = 1;
    ITfThreadMgr* manager_ = nullptr;
    TfClientId client_ = TF_CLIENTID_NULL;
    DWORD focusCookie_ = TF_INVALID_COOKIE;
    TfGuidAtom plainText_ = TF_INVALID_GUIDATOM;
    ITfComposition* composition_ = nullptr;
    // Where `composition_` is.
    ITfContext* context_ = nullptr;
    // Where a word is typed into the text itself, with no composition, and that word: the address bar of
    // a browser underlines every composition, whatever it is told (`applyPlainly`).
    ITfContext* plainIn_ = nullptr;
    WCHAR plainWord_[128] = {};
    LONG plainLength_ = 0;
    // What is still to be done to the word once `owedKey_` has taken the place of what the bar added.
    Edit owed_;
    LONG owedSame_ = 0, owedOld_ = 0;
    WCHAR owedKey_ = 0;
    // Of the word about to start.
    bool startsPlainly_ = false;
    // Lynk Key ends the composition itself, so the word is not to be left again.
    bool isEnding_ = false;
    // The app tells that the caret is right after the word, so one elsewhere was moved there.
    bool tellsCaret_ = false;
    // The key that ended the last word. Windows may announce it once more.
    WPARAM endedBy_ = 0;
    // Gets no picture: it passes on what the app is to get after the word (`afterWord`).
    HWND relay_ = nullptr;
    HHOOK hook_ = nullptr;
    // The old field in which Windows ended the last word, until the next key or click.
    HWND endedIn_ = nullptr;
    // The field of the old kind with the open word, marked for the app (`markWord`).
    HWND openIn_ = nullptr;
    UINT32 options_ = 0;
    Typing typing_;
};
