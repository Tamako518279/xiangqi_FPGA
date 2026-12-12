# 100MHz clock
set_property PACKAGE_PIN P17 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 [get_ports clk]

# UART TX: FPGA -> PC
set_property PACKAGE_PIN T4 [get_ports uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx]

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

# EGO1 left four digits (red clock), segment bus [7:0] = a,b,c,d,e,f,g,dp.
set_property -dict {PACKAGE_PIN B4 IOSTANDARD LVCMOS33} [get_ports {red_seg[7]}]
set_property -dict {PACKAGE_PIN A4 IOSTANDARD LVCMOS33} [get_ports {red_seg[6]}]
set_property -dict {PACKAGE_PIN A3 IOSTANDARD LVCMOS33} [get_ports {red_seg[5]}]
set_property -dict {PACKAGE_PIN B1 IOSTANDARD LVCMOS33} [get_ports {red_seg[4]}]
set_property -dict {PACKAGE_PIN A1 IOSTANDARD LVCMOS33} [get_ports {red_seg[3]}]
set_property -dict {PACKAGE_PIN B3 IOSTANDARD LVCMOS33} [get_ports {red_seg[2]}]
set_property -dict {PACKAGE_PIN B2 IOSTANDARD LVCMOS33} [get_ports {red_seg[1]}]
set_property -dict {PACKAGE_PIN D5 IOSTANDARD LVCMOS33} [get_ports {red_seg[0]}]
# Digit enables [0] to [3] run left to right: BIT1 to BIT4.
set_property -dict {PACKAGE_PIN G2 IOSTANDARD LVCMOS33} [get_ports {red_digit_en[0]}]
set_property -dict {PACKAGE_PIN C2 IOSTANDARD LVCMOS33} [get_ports {red_digit_en[1]}]
set_property -dict {PACKAGE_PIN C1 IOSTANDARD LVCMOS33} [get_ports {red_digit_en[2]}]
set_property -dict {PACKAGE_PIN H1 IOSTANDARD LVCMOS33} [get_ports {red_digit_en[3]}]

# EGO1 right four digits (black clock), segment bus [7:0] = a,b,c,d,e,f,g,dp.
set_property -dict {PACKAGE_PIN D4 IOSTANDARD LVCMOS33} [get_ports {black_seg[7]}]
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports {black_seg[6]}]
set_property -dict {PACKAGE_PIN D3 IOSTANDARD LVCMOS33} [get_ports {black_seg[5]}]
set_property -dict {PACKAGE_PIN F4 IOSTANDARD LVCMOS33} [get_ports {black_seg[4]}]
set_property -dict {PACKAGE_PIN F3 IOSTANDARD LVCMOS33} [get_ports {black_seg[3]}]
set_property -dict {PACKAGE_PIN E2 IOSTANDARD LVCMOS33} [get_ports {black_seg[2]}]
set_property -dict {PACKAGE_PIN D2 IOSTANDARD LVCMOS33} [get_ports {black_seg[1]}]
set_property -dict {PACKAGE_PIN H2 IOSTANDARD LVCMOS33} [get_ports {black_seg[0]}]
# Digit enables [0] to [3] run left to right: BIT5 to BIT8.
set_property -dict {PACKAGE_PIN G1 IOSTANDARD LVCMOS33} [get_ports {black_digit_en[0]}]
set_property -dict {PACKAGE_PIN F1 IOSTANDARD LVCMOS33} [get_ports {black_digit_en[1]}]
set_property -dict {PACKAGE_PIN E1 IOSTANDARD LVCMOS33} [get_ports {black_digit_en[2]}]
set_property -dict {PACKAGE_PIN G6 IOSTANDARD LVCMOS33} [get_ports {black_digit_en[3]}]
