NASM ?= nasm
LD ?= ld

BUILD_DIR := build
SOURCE := src/main.asm
OBJECT := $(BUILD_DIR)/main.o
TARGET := $(BUILD_DIR)/safe

.PHONY: all clean test

all: $(TARGET)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(OBJECT): $(SOURCE) | $(BUILD_DIR)
	$(NASM) -f elf64 -Wall -Werror -o $@ $<

$(TARGET): $(OBJECT)
	$(LD) -m elf_x86_64 -o $@ $<

test: $(TARGET)
	./$(TARGET)

clean:
	rm -rf $(BUILD_DIR)
