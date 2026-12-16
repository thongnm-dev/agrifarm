# Kiểm thử lõi điều khiển trên máy tính. Build cho ESP32 dùng PlatformIO: pio run
ARDUINOJSON_VERSION := 7.4.2
BUILD := .build
CXX ?= g++
CXXFLAGS := -std=c++17 -Wall -Wextra -Werror -Wno-maybe-uninitialized -O1 -g -fsanitize=address,undefined -isystem $(BUILD) -Ilib/agrifarm_core/src

.PHONY: test clean

test: $(BUILD)/controller_test
	$(BUILD)/controller_test

$(BUILD)/ArduinoJson.h:
	mkdir -p $(BUILD)
	curl -sSLf -o $@ https://github.com/bblanchon/ArduinoJson/releases/download/v$(ARDUINOJSON_VERSION)/ArduinoJson-v$(ARDUINOJSON_VERSION).h

$(BUILD)/controller_test: $(BUILD)/ArduinoJson.h lib/agrifarm_core/src/controller.cpp lib/agrifarm_core/src/controller.h test/host/controller_test.cpp
	$(CXX) $(CXXFLAGS) -o $@ lib/agrifarm_core/src/controller.cpp test/host/controller_test.cpp

clean:
	rm -rf $(BUILD)
