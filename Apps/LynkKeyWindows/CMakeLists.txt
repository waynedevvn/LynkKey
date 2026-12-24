# The text service and its typing test, built by build.ps1.
cmake_minimum_required(VERSION 3.25)
project(LynkKeyTextService LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
# Without the Visual C++ runtime to install: this library goes into every app.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
add_compile_definitions(UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00)
add_compile_options(/W4 /WX /utf-8 /permissive- /guard:cf)
add_link_options(/guard:cf)

add_library(LynkKeyTextService SHARED
    TextService/Module.cpp TextService/TextService.cpp TextService/Typing.cpp
    TextService/LynkKeyTextService.def)
target_link_libraries(LynkKeyTextService PRIVATE uuid ole32 oleaut32 advapi32 user32)

add_executable(TypingTest Tests/TypingTest.cpp)
target_link_libraries(TypingTest PRIVATE uuid ole32 oleaut32 user32 uiautomationcore)
