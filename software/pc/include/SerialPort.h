#pragma once

#include <cstddef>
#include <cstdint>
#include <string>

namespace xiangqi {

class SerialPort {
public:
    SerialPort(const std::string& name, unsigned long baudRate);
    ~SerialPort();

    SerialPort(const SerialPort&) = delete;
    SerialPort& operator=(const SerialPort&) = delete;

    std::size_t Read(std::uint8_t* buffer, std::size_t capacity);

private:
    void* handle_ = nullptr;
};

}