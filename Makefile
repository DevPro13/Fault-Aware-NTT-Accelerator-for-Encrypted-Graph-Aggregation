IVERILOG = iverilog
VVP      = vvp

BUILD_DIR = build
TB        = tb.sv

SRC =src/GNN_accelerator_design.sv

OUT = $(BUILD_DIR)/tb.out

all: compile run

compile:
	mkdir -p $(BUILD_DIR)
	$(IVERILOG) -g2012 -o $(OUT) $(SRC) $(TB)

run:
	$(VVP) $(OUT)

clean:
	rm -rf $(BUILD_DIR)