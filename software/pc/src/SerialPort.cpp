#include "SerialPort.h"

#ifdef _WIN32

#include <windows.h>

#include <system_error>

namespace xiangqi {
namespace {

void CheckSerialCall(BOOL success, const char* operation) {
    if (!success) {
        const auto error = static_cast<int>(GetLastError());
        throw std::system_error(error, std::system_category(), operation);
    }
}

}

SerialPort::SerialPort(const std::string& name, unsigned long baudRate) {
    const std::string path = "\\\\.\\" + name;
    HANDLE handle = CreateFileA(path.c_str(), GENERIC_READ | GENERIC_WRITE,
                               0, nullptr, OPEN_EXISTING, 0, nullptr);
    CheckSerialCall(handle != INVALID_HANDLE_VALUE, "Open serial port");

    try {
        DCB settings{};//DCB是定义串行通信设备的控制设施，这里可以类比STM32标准库中对外设结构体的配置
        settings.DCBlength = sizeof(settings);
        CheckSerialCall(GetCommState(handle, &settings), "GetCommState");
        settings.BaudRate = baudRate;
        settings.ByteSize = 8;
        settings.Parity = NOPARITY;
        settings.StopBits = ONESTOPBIT;
        settings.fBinary = TRUE;
        settings.fParity = FALSE;
        settings.fOutxCtsFlow = FALSE;
        settings.fOutxDsrFlow = FALSE;
        settings.fDsrSensitivity = FALSE;
        settings.fDtrControl = DTR_CONTROL_DISABLE;
        settings.fRtsControl = RTS_CONTROL_DISABLE;
        settings.fOutX = FALSE;
        settings.fInX = FALSE;
        settings.fErrorChar = FALSE;
        settings.fNull = FALSE;
        settings.fAbortOnError = FALSE;
        CheckSerialCall(SetCommState(handle, &settings), "SetCommState");

        // Return buffered bytes immediately, even when there are none.
        COMMTIMEOUTS timeouts{};
        timeouts.ReadIntervalTimeout = MAXDWORD;
        CheckSerialCall(SetCommTimeouts(handle, &timeouts), "SetCommTimeouts");
    } catch (...) {
        CloseHandle(handle);
        throw;
    }

    handle_ = handle;
}

SerialPort::~SerialPort() {
    CloseHandle(handle_);
}

std::size_t SerialPort::Read(std::uint8_t* buffer, std::size_t capacity) {
    DWORD received = 0;
    CheckSerialCall(ReadFile(handle_, buffer, static_cast<DWORD>(capacity), &received, nullptr),
                    "Read serial port");
    return received;
}

}

#else

#include <stdexcept>

namespace xiangqi {

SerialPort::SerialPort(const std::string&, unsigned long) {
    throw std::runtime_error("Serial mode requires Windows");
}

SerialPort::~SerialPort() = default;

std::size_t SerialPort::Read(std::uint8_t*, std::size_t) {
    return 0;
}

}

#endif