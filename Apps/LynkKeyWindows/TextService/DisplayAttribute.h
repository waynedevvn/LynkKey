// How a word looks while it is typed: like the text around it, with no underline (D13).
#pragma once
#include <msctf.h>

#include <new>

#include "Globals.h"

class PlainTextAttribute final : public ITfDisplayAttributeInfo {
public:
    STDMETHODIMP QueryInterface(REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, IID_ITfDisplayAttributeInfo))
            return E_NOINTERFACE;
        *object = static_cast<ITfDisplayAttributeInfo*>(this);
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&references_); }
    STDMETHODIMP_(ULONG) Release() override {
        const LONG left = InterlockedDecrement(&references_);
        if (left == 0) delete this;
        return left;
    }

    STDMETHODIMP GetGUID(GUID* id) override {
        if (!id) return E_INVALIDARG;
        *id = kPlainText;
        return S_OK;
    }
    STDMETHODIMP GetDescription(BSTR* text) override {
        if (!text) return E_INVALIDARG;
        *text = SysAllocString(L"Lynk Key");
        return *text ? S_OK : E_OUTOFMEMORY;
    }
    STDMETHODIMP GetAttributeInfo(TF_DISPLAYATTRIBUTE* look) override {
        if (!look) return E_INVALIDARG;
        *look = {};
        look->crText.type = TF_CT_NONE;
        look->crBk.type = TF_CT_NONE;
        look->lsStyle = TF_LS_NONE;
        look->crLine.type = TF_CT_NONE;
        look->bAttr = TF_ATTR_INPUT;
        return S_OK;
    }
    STDMETHODIMP SetAttributeInfo(const TF_DISPLAYATTRIBUTE*) override { return E_NOTIMPL; }
    STDMETHODIMP Reset() override { return S_OK; }

private:
    ~PlainTextAttribute() = default;
    LONG references_ = 1;
};

// The list of that one look.
class PlainTextAttributes final : public IEnumTfDisplayAttributeInfo {
public:
    STDMETHODIMP QueryInterface(REFIID id, void** object) override {
        if (!object) return E_INVALIDARG;
        *object = nullptr;
        if (!IsEqualIID(id, IID_IUnknown) && !IsEqualIID(id, IID_IEnumTfDisplayAttributeInfo))
            return E_NOINTERFACE;
        *object = static_cast<IEnumTfDisplayAttributeInfo*>(this);
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&references_); }
    STDMETHODIMP_(ULONG) Release() override {
        const LONG left = InterlockedDecrement(&references_);
        if (left == 0) delete this;
        return left;
    }

    STDMETHODIMP Clone(IEnumTfDisplayAttributeInfo** copy) override {
        if (!copy) return E_INVALIDARG;
        auto* made = new (std::nothrow) PlainTextAttributes();
        if (made) made->isDone_ = isDone_;
        *copy = made;
        return made ? S_OK : E_OUTOFMEMORY;
    }
    STDMETHODIMP Next(ULONG count, ITfDisplayAttributeInfo** infos, ULONG* fetched) override {
        ULONG given = 0;
        if (count > 0 && !isDone_) {
            if (!infos) return E_INVALIDARG;
            infos[0] = new (std::nothrow) PlainTextAttribute();
            if (!infos[0]) return E_OUTOFMEMORY;
            isDone_ = true;
            given = 1;
        }
        if (fetched) *fetched = given;
        return given == count ? S_OK : S_FALSE;
    }
    STDMETHODIMP Reset() override {
        isDone_ = false;
        return S_OK;
    }
    STDMETHODIMP Skip(ULONG count) override {
        if (count == 0) return S_OK;
        const bool wasDone = isDone_;
        isDone_ = true;
        return count == 1 && !wasDone ? S_OK : S_FALSE;
    }

private:
    ~PlainTextAttributes() = default;
    LONG references_ = 1;
    bool isDone_ = false;
};
