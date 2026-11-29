# 100MHz clock
set_property PACKAGE_PIN P17 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 [get_ports clk]

# UART TX: FPGA -> PC
set_property PACKAGE_PIN T4 [get_ports uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx]

set_property PACKAGE_PIN P15 [get_ports rst]
set_property IOSTANDARD LVCMOS33 [get_ports rst]

set_property PACKAGE_PIN P15 [get_ports rst]
set_property IOSTANDARD LVCMOS33 [get_ports rst]

set_property PACKAGE_PIN R11 [get_ports {key_direct[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {key_direct[0]}]

set_property PACKAGE_PIN V1 [get_ports {key_direct[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {key_direct[1]}]


set_property PACKAGE_PIN R17 [get_ports {key_direct[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {key_direct[2]}]

set_property PACKAGE_PIN U4 [get_ports {key_direct[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {key_direct[3]}]

set_property PACKAGE_PIN R15 [get_ports key_confirm]
set_property IOSTANDARD LVCMOS33 [get_ports key_confirm]