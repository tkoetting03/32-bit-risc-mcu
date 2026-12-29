# Directories
RTL_DIR   := src/rtl
TB_DIR    := src/tb
BUILD_DIR := build

# Tools and flags
IVERILOG       := iverilog
IVERILOG_FLAGS := -g2012 -Wall -Wno-timescale -Wno-portbind
VVP            := vvp
VVP_FLAGS      :=

# Ensure build directory exists without triggering timestamp rebuilds
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# Helper: $(call compile_tb,<bench_name>,<tb_file>,<rtl_files...>)
define compile_tb
$(BUILD_DIR)/$(1).out: $(TB_DIR)/$(2) $(3) | $(BUILD_DIR)
	@echo "Compiling $(1)..."
	$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o $$@ $(TB_DIR)/$(2) $(3)
endef

# System/peripheral benches
$(eval $(call compile_tb,main_tb,main_tb.sv,$(RTL_DIR)/main.v))
$(eval $(call compile_tb,uart_rx_tb,uart_rx_tb.sv,$(RTL_DIR)/uart_rx.v))
$(eval $(call compile_tb,uart_tx_tb,uart_tx_tb.sv,$(RTL_DIR)/uart_tx.v))
$(eval $(call compile_tb,gpio_tb,gpio_tb.sv,$(RTL_DIR)/gpio.v))

# RV32I unit benches
$(eval $(call compile_tb,alu_tb,alu_tb.sv,$(RTL_DIR)/alu.v))
$(eval $(call compile_tb,alu_control_tb,alu_control_tb.sv,$(RTL_DIR)/alu_control.v))
$(eval $(call compile_tb,branch_comparator_tb,branch_comparator_tb.sv,$(RTL_DIR)/branch_comparator.v))
$(eval $(call compile_tb,immediate_tb,immediate_tb.sv,$(RTL_DIR)/immediate.v))
$(eval $(call compile_tb,pc_reg_tb,pc_reg_tb.sv,$(RTL_DIR)/pc_reg.v))
$(eval $(call compile_tb,register_tb,register_tb.sv,$(RTL_DIR)/register.v))
$(eval $(call compile_tb,i_memory_tb,i_memory_tb.sv,$(RTL_DIR)/i_memory.v))
$(eval $(call compile_tb,d_memory_tb,d_memory_tb.sv,$(RTL_DIR)/d_memory.v))
$(eval $(call compile_tb,sram_control_tb,sram_control_tb.sv,$(RTL_DIR)/sram_control.v))

# Integration benches (adjust RTL lists if your benches expect stubs/submodules)
$(eval $(call compile_tb,core_tb,core_tb.v,$(RTL_DIR)/core.v $(RTL_DIR)/pc_reg.v $(RTL_DIR)/pc_adder.v $(RTL_DIR)/immediate.v $(RTL_DIR)/register.v $(RTL_DIR)/alu_control.v $(RTL_DIR)/alu.v $(RTL_DIR)/branch_comparator.v $(RTL_DIR)/i_memory.v $(RTL_DIR)/main.v))
$(eval $(call compile_tb,top_tb,top_tb.sv,$(RTL_DIR)/top.v $(RTL_DIR)/core.v $(RTL_DIR)/pc_reg.v $(RTL_DIR)/pc_adder.v $(RTL_DIR)/immediate.v $(RTL_DIR)/register.v $(RTL_DIR)/alu_control.v $(RTL_DIR)/alu.v $(RTL_DIR)/branch_comparator.v $(RTL_DIR)/i_memory.v $(RTL_DIR)/d_memory.v $(RTL_DIR)/sram_control.v $(RTL_DIR)/gpio.v $(RTL_DIR)/uart_rx.v $(RTL_DIR)/uart_tx.v $(RTL_DIR)/main.v))
# Regression suite
PERIPH_TESTS := main_tb uart_rx_tb uart_tx_tb gpio_tb
UNIT_TESTS   := alu_tb alu_control_tb branch_comparator_tb immediate_tb pc_reg_tb register_tb i_memory_tb d_memory_tb sram_control_tb
INTEG_TESTS  := core_tb top_tb

REGRESSION_TESTS := $(PERIPH_TESTS) $(UNIT_TESTS) $(INTEG_TESTS)
SIM_EXES         := $(addprefix $(BUILD_DIR)/,$(addsuffix .out,$(REGRESSION_TESTS)))

.PHONY: all test regress run-% wave-% clean help lint

all: $(SIM_EXES)

run-%: $(BUILD_DIR)/%.out
	@echo "Running $*..."
	$(VVP) $(VVP_FLAGS) $<

test: $(SIM_EXES)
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
	if [ $$failed -ne 0 ]; then \
		echo "REGRESSION FAILED ($$failed bench(es) failed)"; \
		exit 1; \
	fi; \
	echo "ALL REGRESSION TESTS PASSED"

regress: test

wave-%: $(BUILD_DIR)/%.vcd
	gtkwave $< &

clean:
	rm -rf $(BUILD_DIR)
	rm -f *.vcd $(TB_DIR)/*.vcd

help:
	@echo "Regression benches: $(REGRESSION_TESTS)"
	@echo "Targets: all, test, regress, run-<name>, wave-<name>, lint, clean, help"

lint:
	@status=0; \
	for f in $(RTL_DIR)/*.v; do \
		echo "Checking $$f..."; \
		$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o /dev/null $$f || status=1; \
	done; \
	for tb in $(TB_DIR)/*.sv $(TB_DIR)/*.v; do \
		case "$$tb" in *main_tv.sv) continue ;; esac; \
		echo "Checking $$tb..."; \
		$(IVERILOG) $(IVERILOG_FLAGS) -I $(RTL_DIR) -o /dev/null $$tb || status=1; \
	done; \
	exit $$status