vlib work
vlog apb_slave.v apb_tb.sv
vsim -voptargs=+acc work.apb_tb
add wave -radix hex /apb_tb/PCLK /apb_tb/PRESETn /apb_tb/PSEL /apb_tb/PENABLE /apb_tb/PWRITE /apb_tb/PADDR /apb_tb/PWDATA /apb_tb/PRDATA /apb_tb/PREADY /apb_tb/PSLVERR
run -all
wave zoom full
