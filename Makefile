NASM ?= nasm
LD ?= ld

BUILD_DIR := build
SOURCE := src/main.asm
INCLUDES := src/
OBJECT := $(BUILD_DIR)/main.o
TARGET := $(BUILD_DIR)/safe

.PHONY: all clean test

all: $(TARGET)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(OBJECT): $(SOURCE) src/lexer.asm | $(BUILD_DIR)
	$(NASM) -I $(INCLUDES) -f elf64 -Wall -Werror -o $@ $(SOURCE)

$(TARGET): $(OBJECT)
	$(LD) -m elf_x86_64 -o $@ $<

test: $(TARGET)
	sh tests/run.sh ./$(TARGET)

clean:
	rm -rf $(BUILD_DIR)
