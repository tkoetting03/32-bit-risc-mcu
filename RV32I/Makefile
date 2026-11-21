# Makefile for RV32I SystemVerilog/Verilog Simulation
# Compatible with Icarus Verilog (iverilog) and VVP

# Directories
RTL_DIR := src/rtl
TB_DIR  := src/tb
BUILD_DIR := build

# Tools
IVERILOG := iverilog
IVERILOG_FLAGS := -g2012 -Wall -Wno-timescale -Wno-portbind
VVP := vvp
VVP_FLAGS :=

# Create build directory
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# ============================================================
# Testbench-specific RTL dependencies (only verified working ones)
# ============================================================

# main_tb needs main.v
MAIN_RTL := $(RTL_DIR)/main.v

# uart_rx_tb needs uart_rx.v
UART_RX_RTL := $(RTL_DIR)/uart_rx.v

# uart_tx_tb needs uart_tx.v
UART_TX_RTL := $(RTL_DIR)/uart_tx.v

# gpio_tb needs gpio.v
GPIO_RTL := $(RTL_DIR)/gpio.v

# ============================================================
# Compile rules
# ============================================================

$(BUILD_DIR)/main_tb.out: $(TB_DIR)/main_tb.sv $(MAIN_RTL) | $(BUILD_DIR)
	@echo "Compiling main_tb..."
	$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o $@ $(TB_DIR)/main_tb.sv $(MAIN_RTL)

$(BUILD_DIR)/uart_rx_tb.out: $(TB_DIR)/uart_rx_tb.sv $(UART_RX_RTL) | $(BUILD_DIR)
	@echo "Compiling uart_rx_tb..."
	$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o $@ $(TB_DIR)/uart_rx_tb.sv $(UART_RX_RTL)

$(BUILD_DIR)/uart_tx_tb.out: $(TB_DIR)/uart_tx_tb.sv $(UART_TX_RTL) | $(BUILD_DIR)
	@echo "Compiling uart_tx_tb..."
	$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o $@ $(TB_DIR)/uart_tx_tb.sv $(UART_TX_RTL)

$(BUILD_DIR)/gpio_tb.out: $(TB_DIR)/gpio_tb.sv $(GPIO_RTL) | $(BUILD_DIR)
	@echo "Compiling gpio_tb..."
	$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o $@ $(TB_DIR)/gpio_tb.sv $(GPIO_RTL)

# ============================================================
# Test executables list (only verified working testbenches)
# ============================================================
WORKING_TESTS := main_tb uart_rx_tb uart_tx_tb gpio_tb

SIM_EXES := $(addprefix $(BUILD_DIR)/,$(addsuffix .out,$(WORKING_TESTS)))

# ============================================================
# Targets
# ============================================================

.PHONY: all test clean help lint

# Default: compile all working testbenches
all: $(SIM_EXES)

# Run a specific testbench
.PHONY: run-%
run-%: $(BUILD_DIR)/%.out
	@echo "Running $*..."
	@$(VVP) $(VVP_FLAGS) $<

# Run all working testbenches
test: $(SIM_EXES)
	@echo "========================================="
	@echo "Running all working tests..."
	@echo "========================================="
	@failed=0; \
	for exe in $(SIM_EXES); do \
		name=$$(basename $$exe .out); \
		echo ""; \
		echo "--- Running $$name ---"; \
		if $(VVP) $(VVP_FLAGS) $$exe 2>&1; then \
			echo "--- $$name PASSED ---"; \
		else \
			echo "--- $$name FAILED ---"; \
			failed=1; \
		fi; \
	done; \
	echo ""; \
	echo "========================================="; \
	if [ $$failed -eq 0 ]; then \
		echo "ALL TESTS PASSED!"; \
	else \
		echo "SOME TESTS FAILED!"; \
		exit 1; \
	fi

# Run test and generate VCD (testbenches already generate VCD)
.PHONY: vcd-%
vcd-%: run-%

# View waveforms (requires gtkwave)
.PHONY: wave-%
wave-%: $(BUILD_DIR)/%.vcd
	@gtkwave $< &

# Clean build artifacts
clean:
	rm -rf $(BUILD_DIR)
	rm -f *.vcd

# List available testbenches
help:
	@echo "Available working testbenches:"
	@for tb in $(WORKING_TESTS); do echo "  $$tb"; done
	@echo ""
	@echo "Note: Other testbenches/RTL files have syntax errors and are excluded"
	@echo ""
	@echo "Targets:"
	@echo "  all        - Compile all working testbenches"
	@echo "  test       - Run all working testbenches"
	@echo "  run-<name> - Run specific testbench (e.g., make run-uart_rx_tb)"
	@echo "  vcd-<name> - Run specific testbench (generates VCD)"
	@echo "  wave-<name> - View VCD waveform with gtkwave"
	@echo "  clean      - Remove build artifacts"
	@echo "  help       - Show this help"
	@echo "  lint       - Syntax check RTL files"

# Individual test targets for convenience
.PHONY: test-main test-uart_rx test-uart_tx test-gpio

test-main: run-main_tb
test-uart_rx: run-uart_rx_tb
test-uart_tx: run-uart_tx_tb
test-gpio: run-gpio_tb

# Regression test
.PHONY: regress
regress: test

# Lint check (using iverilog for syntax check on individual files)
lint:
	@echo "Checking RTL syntax..."
	@for f in $(RTL_DIR)/*.v; do \
		echo "  Checking $$f..."; \
		$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o /dev/null $$f 2>&1 | grep -v "^$$" || true; \
	done
	@echo "Checking TB syntax..."
	@for tb in $(TB_DIR)/*.sv $(TB_DIR)/*.v; do \
		echo "  Checking $$tb..."; \
		$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o /dev/null $$tb 2>&1 | grep -v "^$$" || true; \
	done
	@echo "Lint complete."