#pragma once
#include <windows.h>

// The text service's identity. It never changes: Windows keeps the user's keyboard list by it.
// {EBB686E6-1601-4278-AF89-DF31DE88DBA2}
inline constexpr GUID kTextServiceClass = {
    0xebb686e6, 0x1601, 0x4278, {0xaf, 0x89, 0xdf, 0x31, 0xde, 0x88, 0xdb, 0xa2}};
// {9E5CD55F-66F1-45DF-984D-2697800516D6}
inline constexpr GUID kProfile = {
    0x9e5cd55f, 0x66f1, 0x45df, {0x98, 0x4d, 0x26, 0x97, 0x80, 0x05, 0x16, 0xd6}};
// {2364F431-132B-48E0-A157-1FCEFF34AC2C}
inline constexpr GUID kPlainText = {
    0x2364f431, 0x132b, 0x48e0, {0xa1, 0x57, 0x1f, 0xce, 0xff, 0x34, 0xac, 0x2c}};

// Vietnamese (Vietnam).
inline constexpr LANGID kLanguage = 0x042A;

extern HINSTANCE module;
extern LONG objects;

// The path of `name` in the folder of this library; false when it does not fit.
bool pathBesideModule(const WCHAR* name, WCHAR (&path)[MAX_PATH]);

// The options the settings app wrote; 0, which means the defaults, when it wrote none.
UINT32 writtenOptions();
